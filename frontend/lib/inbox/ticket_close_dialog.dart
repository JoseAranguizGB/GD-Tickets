// Solicita la fecha efectiva de cierre y mantiene separada la confirmación.
import 'package:flutter/material.dart';

class TicketCloseDialog extends StatefulWidget {
  const TicketCloseDialog({super.key, this.previous});

  final String? previous;

  @override
  State<TicketCloseDialog> createState() => _TicketCloseDialogState();
}

class _TicketCloseDialogState extends State<TicketCloseDialog> {
  late DateTime _closed =
      DateTime.tryParse(widget.previous ?? '')?.toLocal() ?? DateTime.now();

  Future<void> _change() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _closed,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_closed),
    );
    if (!mounted || time == null) return;
    setState(
      () => _closed = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final correcting = widget.previous != null;
    final local = MaterialLocalizations.of(context);
    final day = local.formatCompactDate(_closed);
    final time = local.formatTimeOfDay(
      TimeOfDay.fromDateTime(_closed),
      alwaysUse24HourFormat: true,
    );
    return AlertDialog(
      title: Text(correcting ? 'Corregir fecha de cierre' : 'Cerrar ticket'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              correcting
                  ? 'El resultado se recalculará con el calendario y el objetivo del cierre original.'
                  : 'El tiempo hábil se calculará desde la recepción hasta la fecha efectiva de cierre.',
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fecha efectiva de cierre'),
              subtitle: Text('$day $time'),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _change,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, _closed.toUtc().toIso8601String()),
          child: Text(correcting ? 'Guardar corrección' : 'Confirmar cierre'),
        ),
      ],
    );
  }
}
