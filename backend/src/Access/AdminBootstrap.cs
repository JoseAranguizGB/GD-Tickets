// Crea el primer administrador una sola vez desde la consola.
internal static class AdminBootstrap
{
    public static async Task<int> RunAsync(AccessStore store)
    {
        var databaseName = await store.GetDatabaseNameAsync();
        Console.WriteLine($"Base de datos de destino: {databaseName}");
        Console.Write("Escribe el nombre de la base para confirmar: ");
        if (!string.Equals(Console.ReadLine(), databaseName, StringComparison.Ordinal))
        {
            Console.Error.WriteLine("Destino sin confirmar. No se creó la cuenta.");
            return 1;
        }

        Console.Write("Correo del administrador: ");
        var email = Console.ReadLine()?.Trim().ToLowerInvariant();
        if (email is null || email.Length > 254 ||
            !System.Net.Mail.MailAddress.TryCreate(email, out var address) || address.Address != email)
        {
            Console.Error.WriteLine("Ingresa un correo válido.");
            return 1;
        }

        Console.Write("Contraseña: ");
        var password = ReadPassword();
        Console.Write("Confirma la contraseña: ");
        var confirmation = ReadPassword();

        if (password != confirmation || password.Length is < 6 or > 128 ||
            !password.Any(char.IsUpper) || !password.Any(char.IsLower) ||
            !password.Any(char.IsDigit) || !password.Any(value => char.IsPunctuation(value) || char.IsSymbol(value)))
        {
            Console.Error.WriteLine("Usa entre 6 y 128 caracteres con mayúscula, minúscula, número y símbolo. Confirma la misma contraseña.");
            return 1;
        }

        if (!await store.BootstrapAsync(email, password))
        {
            Console.Error.WriteLine("Ya se creó el administrador inicial en esta base.");
            return 1;
        }

        Console.WriteLine("Administrador inicial creado.");
        return 0;
    }

    private static string ReadPassword()
    {
        if (Console.IsInputRedirected)
            return Console.ReadLine() ?? "";

        var password = new System.Text.StringBuilder();
        while (true)
        {
            var key = Console.ReadKey(intercept: true);
            if (key.Key == ConsoleKey.Enter)
                break;
            if (key.Key == ConsoleKey.Backspace && password.Length > 0)
                password.Length--;
            else if (!char.IsControl(key.KeyChar))
                password.Append(key.KeyChar);
        }

        Console.WriteLine();
        return password.ToString();
    }
}
