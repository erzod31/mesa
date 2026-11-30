part of '../pages.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.store,
    required this.timers,
    required this.onExample,
    required this.onImport,
  });
  final Cookbook store;
  final KitchenTimers timers;
  final VoidCallback onExample, onImport;
  @override
  Widget build(BuildContext context) {
    final s = store;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        24,
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        80,
      ),
      children: [
        MesaPageHeader(
          title: 'Mi espacio',
          subtitle:
              '${s.profile} · ${s.role == 'admin'
                  ? 'Administrador'
                  : s.role == 'reader'
                  ? 'Lectura'
                  : 'Puede editar'}',
        ),
        if (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.windows) ...[
          label('Aplicación'),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AppUpdatePage(
                  client: s.client,
                  beforeClose: s.flushForAppUpdate,
                ),
              ),
            ),
            icon: const Icon(Icons.system_update_alt),
            label: const Text('Actualizar Mesa'),
          ),
          const Text('Busca nuevas versiones de Mesa para este dispositivo.'),
        ],
        ExpansionTile(
          leading: const Icon(Icons.people_outline_rounded),
          title: const Text('Familia y conexión'),
          children: [
            Text(s.status),
            const SizedBox(height: 12),
            SelectableText(
              s.url.isEmpty
                  ? 'Usa Mesa sin conexión o enlaza el servidor familiar con Tailscale.'
                  : s.url,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => connectDialog(context, s),
                  icon: const Icon(Icons.link),
                  label: Text(
                    s.url.isEmpty
                        ? 'Conectar con la familia'
                        : 'Revisar conexión',
                  ),
                ),
                if (s.url.isNotEmpty)
                  OutlinedButton(
                    onPressed: () => s.sync(),
                    child: const Text('Actualizar ahora'),
                  ),
                if (s.role == 'admin')
                  OutlinedButton.icon(
                    onPressed: () => inviteDialog(context, s),
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Invitar familiar'),
                  ),
                if (s.role == 'admin')
                  OutlinedButton(
                    onPressed: () => membersDialog(context, s),
                    child: const Text('Miembros'),
                  ),
                if (s.url.isNotEmpty)
                  TextButton(
                    onPressed: () => guard(context, () async {
                      if (await confirm(
                        context,
                        '¿Desconectar este dispositivo?',
                        'Las recetas descargadas quedan aquí. Exporta antes de cambiar de familia. Debes sincronizar los cambios pendientes.',
                      )) {
                        await s.disconnect();
                      }
                    }),
                    child: const Text('Desconectar'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: const Text('Guardar y recuperar'),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => exportDialog(context, s),
                  icon: const Icon(Icons.download),
                  label: const Text('Exportar datos'),
                ),
                if (s.editable)
                  OutlinedButton.icon(
                    onPressed: () => importFile(context, s),
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Importar archivo Mesa'),
                  ),
                if (s.editable)
                  OutlinedButton.icon(
                    onPressed: onImport,
                    icon: const Icon(Icons.content_paste),
                    label: const Text('Pegar receta o enlace'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => trashDialog(context, s),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Papelera'),
                ),
                if (s.role == 'admin')
                  OutlinedButton.icon(
                    onPressed: () => guard(context, () async {
                      await s.request('POST', '/v1/backup');
                      if (context.mounted) {
                        message(
                          context,
                          'Copia completa guardada en data/backups del ordenador servidor.',
                        );
                      }
                    }),
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Copia del servidor'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Las exportaciones contienen recetas y enlaces a fotos, sin claves de acceso. La copia del servidor también conserva miembros e historial. Guarda una copia fuera del ordenador.',
              style: TextStyle(fontSize: 13, height: 1.6),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Apariencia y ejemplos'),
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tema oscuro'),
              value: s.dark,
              onChanged: (v) => s.preference('dark', v.toString()),
            ),
            if (s.editable)
              TextButton.icon(
                onPressed: onExample,
                icon: const Icon(Icons.restaurant_menu),
                label: const Text('Añadir tres recetas de ejemplo'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          leading: const Icon(Icons.timer_outlined),
          title: const Text('Temporizadores'),
          initiallyExpanded: timers.items.isNotEmpty,
          children: [
            OutlinedButton.icon(
              onPressed: () => timerDialog(context, timers),
              icon: const Icon(Icons.timer_outlined),
              label: const Text('Nuevo temporizador'),
            ),
            TimerList(timers: timers),
          ],
        ),
        const SizedBox(height: 12),
        const ExpansionTile(
          leading: Icon(Icons.info_outline_rounded),
          title: Text('Acerca de Mesa'),
          children: [
            Text(
              'Las recetas y los borradores se guardan en este dispositivo. La familia se actualiza al abrir la app y cada 15 segundos mientras está abierta. Tailscale debe estar conectado; el ordenador servidor debe estar encendido. Las raciones y la importación automática requieren una revisión humana.',
              style: TextStyle(height: 1.6),
            ),
          ],
        ),
      ],
    );
  }
}

