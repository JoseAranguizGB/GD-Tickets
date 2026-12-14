// Calcula el tiempo hábil aplicando jornadas y excepciones en la zona de Santiago.
using Npgsql;
using NpgsqlTypes;

internal sealed record CalendarRule(Guid Id, int? Weekday, DateOnly? LocalDate, bool Active, bool Closed,
    TimeOnly? OpensAt, TimeOnly? ClosesAt, string Description);

internal sealed class WorkCalendar(NpgsqlDataSource database)
{
    private static readonly TimeZoneInfo Santiago = TimeZoneInfo.FindSystemTimeZoneById("America/Santiago");
    private const string Columns = "id, weekday, local_date, active, closed, opens_at, closes_at, description";

    public async Task<List<CalendarRule>> ReadRulesAsync()
    {
        await using var command = database.CreateCommand($"SELECT {Columns} FROM work_calendar_rules ORDER BY weekday, local_date");
        await using var reader = await command.ExecuteReaderAsync();
        List<CalendarRule> rules = [];
        while (await reader.ReadAsync())
            rules.Add(ReadRule(reader));
        return rules;
    }

    public async Task<int> SaveRuleAsync(CalendarRule rule, Guid actor, bool create)
    {
        await using var connection = await database.OpenConnectionAsync();
        await using var transaction = await connection.BeginTransactionAsync();
        CalendarRule? before = null;
        if (!create)
        {
            await using var find = new NpgsqlCommand($"SELECT {Columns} FROM work_calendar_rules WHERE id=@id FOR UPDATE",
                connection, transaction);
            find.Parameters.AddWithValue("id", rule.Id);
            await using var reader = await find.ExecuteReaderAsync();
            if (!await reader.ReadAsync())
                return 404;
            before = ReadRule(reader);
            if (before == rule)
                return 200;
        }

        await using var command = new NpgsqlCommand(create ? """
            INSERT INTO work_calendar_rules(id,weekday,local_date,active,closed,opens_at,closes_at,description)
            VALUES(@id,@weekday,@date,@active,@closed,@opens,@closes,@description)
            """ : """
            UPDATE work_calendar_rules SET weekday=@weekday,local_date=@date,active=@active,closed=@closed,
                opens_at=@opens,closes_at=@closes,description=@description WHERE id=@id
            """, connection, transaction);
        command.Parameters.AddWithValue("id", rule.Id);
        command.Parameters.AddWithValue("weekday", NpgsqlDbType.Integer, (object?)rule.Weekday ?? DBNull.Value);
        command.Parameters.AddWithValue("date", NpgsqlDbType.Date, (object?)rule.LocalDate ?? DBNull.Value);
        command.Parameters.AddWithValue("active", rule.Active);
        command.Parameters.AddWithValue("closed", rule.Closed);
        command.Parameters.AddWithValue("opens", NpgsqlDbType.Time, (object?)rule.OpensAt ?? DBNull.Value);
        command.Parameters.AddWithValue("closes", NpgsqlDbType.Time, (object?)rule.ClosesAt ?? DBNull.Value);
        command.Parameters.AddWithValue("description", rule.Description);
        try
        {
            await command.ExecuteNonQueryAsync();
        }
        catch (PostgresException error) when (error.SqlState == PostgresErrorCodes.UniqueViolation)
        {
            return 409;
        }
        await OperationsStore.AuditAsync(connection, transaction, actor, "calendar", rule.Id,
            create ? "create" : "update", before, rule);
        await transaction.CommitAsync();
        return create ? 201 : 200;
    }

    public static TimeSpan Elapsed(DateTimeOffset from, DateTimeOffset until, IEnumerable<CalendarRule> rules)
    {
        var active = rules.Where(rule => rule.Active).ToList();
        var exceptions = active.Where(rule => rule.LocalDate.HasValue).ToDictionary(rule => rule.LocalDate!.Value);
        var weekdays = active.Where(rule => rule.Weekday.HasValue).ToDictionary(rule => rule.Weekday!.Value);
        var startDate = DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(from, Santiago).DateTime);
        var endDate = DateOnly.FromDateTime(TimeZoneInfo.ConvertTime(until, Santiago).DateTime);

        var elapsed = TimeSpan.Zero;
        for (var number = startDate.DayNumber; number <= endDate.DayNumber; number++)
        {
            var day = DateOnly.FromDayNumber(number);
            var rule = exceptions.GetValueOrDefault(day) ?? weekdays.GetValueOrDefault(((int)day.DayOfWeek + 6) % 7 + 1);
            if (rule?.OpensAt is not { } opens || rule.ClosesAt is not { } closes)
                continue;
            var start = Boundary(day, opens, opening: true);
            var end = Boundary(day, closes, opening: false);
            var overlapStart = start > from ? start : from;
            var overlapEnd = end < until ? end : until;
            if (overlapEnd > overlapStart)
                elapsed += overlapEnd - overlapStart;
        }
        return elapsed;
    }

    private static DateTimeOffset Boundary(DateOnly day, TimeOnly time, bool opening)
    {
        var local = day.ToDateTime(time, DateTimeKind.Unspecified);
        while (Santiago.IsInvalidTime(local))
            local = local.AddMinutes(1);
        if (Santiago.IsAmbiguousTime(local))
        {
            var offsets = Santiago.GetAmbiguousTimeOffsets(local);
            return new DateTimeOffset(local, opening ? offsets.Max() : offsets.Min());
        }
        return new DateTimeOffset(TimeZoneInfo.ConvertTimeToUtc(local, Santiago));
    }

    private static CalendarRule ReadRule(NpgsqlDataReader reader) =>
        new(reader.GetGuid(0), NullableValue<int>(reader, 1), NullableValue<DateOnly>(reader, 2),
            reader.GetBoolean(3), reader.GetBoolean(4), NullableValue<TimeOnly>(reader, 5),
            NullableValue<TimeOnly>(reader, 6), reader.GetString(7));
    private static T? NullableValue<T>(NpgsqlDataReader reader, int index) where T : struct =>
        reader.IsDBNull(index) ? null : reader.GetFieldValue<T>(index);
}
