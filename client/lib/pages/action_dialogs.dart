part of '../pages.dart';

Future<bool> confirm(BuildContext context, String title, String text) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    ) ??
    false;

Future<void> connectDialog(
  BuildContext context,
  Cookbook s, {
  String? server,
  String? code,
}) async {
  final address = TextEditingController(text: server ?? s.url),
      credential = TextEditingController(text: code ?? ''),
      name = TextEditingController(
        text: s.profile == 'Mi recetario' ? '' : s.profile,
      );
  var busy = false;
  String? error;
  await showDialog(
    context: context,
    builder: (c) => ManagedDialogBuilder(
      controllers: [address, credential, name],
      builder: (c, set) => AlertDialog(
        title: const Text('Conectar con la familia'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Platform.isWindows
                      ? 'Usa la dirección del servidor y el código de invitación, o carga el archivo de conexión del ordenador.'
                      : 'Activa Tailscale en el teléfono y usa la dirección HTTPS y el código que te entregue el administrador.',
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: address,
                  decoration: const InputDecoration(
                    labelText: 'Dirección del servidor',
                    hintText: 'https://ordenador.familia.ts.net',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: credential,
                  decoration: const InputDecoration(
                    labelText: 'Código de invitación',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Tu nombre'),
                ),
                if (Platform.isWindows)
                  TextButton.icon(
                    onPressed: () => guard(c, () async {
                      final file = await FilePicker.pickFile(
                        type: FileType.custom,
                        allowedExtensions: ['json'],
                      );
                      if (file == null) return;
                      final config = jsonDecode(
                        utf8
                            .decode(
                              (await readLimitedBytes(
                                file.readAsByteStream(),
                                maxBytes: 32000,
                              )),
                            )
                            .replaceFirst('\uFEFF', ''),
                      );
                      await s.connect(
                        config['url'],
                        config['token'],
                        invitation: false,
                      );
                      if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                        Navigator.pop(c);
                      }
                    }),
                    icon: const Icon(Icons.computer),
                    label: const Text('Usar archivo de conexión del ordenador'),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(color: Theme.of(c).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(c),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    set(() => busy = true);
                    try {
                      await s.connect(
                        address.text,
                        credential.text,
                        name: name.text,
                      );
                      if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                        Navigator.pop(c);
                      }
                    } catch (e) {
                      if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                        set(() => error = '$e'.replaceFirst('Exception: ', ''));
                      }
                    } finally {
                      if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                        set(() => busy = false);
                      }
                    }
                  },
            child: Text(busy ? 'Conectando…' : 'Conectar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> inviteDialog(BuildContext context, Cookbook s) async {
  final name = TextEditingController(),
      address = TextEditingController(
        text:
            s.prefs['public_url'] ??
            (s.url.startsWith('https://') ? s.url : ''),
      );
  var role = 'editor';
  Map<String, dynamic>? invite;
  String? error;
  bool busy = false;
  await showDialog(
    context: context,
    builder: (c) => ManagedDialogBuilder(
      controllers: [name, address],
      builder: (c, set) => AlertDialog(
        title: const Text('Invitar a un familiar'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: invite == null
                  ? [
                      TextField(
                        controller: name,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del familiar',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: address,
                        decoration: const InputDecoration(
                          labelText: 'Dirección HTTPS de Tailscale',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        items: const [
                          DropdownMenuItem(
                            value: 'editor',
                            child: Text('Puede editar'),
                          ),
                          DropdownMenuItem(
                            value: 'reader',
                            child: Text('Solo lectura'),
                          ),
                        ],
                        onChanged: (v) => set(() => role = v!),
                        decoration: const InputDecoration(labelText: 'Permiso'),
                      ),
                      if (error != null) Text(error!),
                    ]
                  : [
                      const Text(
                        'En el teléfono: conecta Tailscale, abre Mesa e introduce estos datos. El código funciona una sola vez y caduca en 10 minutos.',
                      ),
                      const SizedBox(height: 16),
                      SelectableText(address.text),
                      const SizedBox(height: 10),
                      SelectableText(
                        invite!['code'],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(12),
                        child: QrImageView(
                          data: Uri(
                            scheme: 'mesa',
                            host: 'connect',
                            queryParameters: {
                              'server': address.text,
                              'code': invite!['code'],
                            },
                          ).toString(),
                          size: 210,
                        ),
                      ),
                      const Text(
                        'Escanéalo con la cámara del teléfono para abrir Mesa.',
                      ),
                    ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cerrar'),
          ),
          if (invite == null)
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      set(() => busy = true);
                      try {
                        final target = s.validateUrl(address.text);
                        if (!target.startsWith('https://')) {
                          throw Exception(
                            'El teléfono necesita una dirección HTTPS de Tailscale.',
                          );
                        }
                        final value = await s.request(
                          'POST',
                          '/v1/invites',
                          body: {
                            'name': name.text.trim().isEmpty
                                ? 'Familiar'
                                : name.text.trim(),
                            'role': role,
                          },
                        );
                        await s.preference('public_url', target);
                        if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                          set(() => invite = Map<String, dynamic>.from(value));
                        }
                      } catch (e) {
                        if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                          set(() => error = '$e');
                        }
                      } finally {
                        if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                          set(() => busy = false);
                        }
                      }
                    },
              child: Text(busy ? 'Creando…' : 'Crear invitación'),
            ),
        ],
      ),
    ),
  );
}

Future<void> membersDialog(
  BuildContext context,
  Cookbook s,
) => guard(context, () async {
  final response = await s.request('GET', '/v1/members');
  final items = response is List ? response : response['members'];
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Miembros de la familia'),
      content: SizedBox(
        width: 450,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final member in items)
              ListTile(
                title: Text(member['name']),
                subtitle: Text(
                  '${member['role']} ${member['revoked'] == true || member['revoked'] == 1 ? '· revocado' : ''}',
                ),
                trailing: member['role'] == 'admin'
                    ? null
                    : IconButton(
                        tooltip: 'Revocar acceso',
                        onPressed: () => guard(c, () async {
                          if (await confirm(
                            c,
                            '¿Revocar este acceso?',
                            'Los datos descargados en su dispositivo permanecen allí. Ya no podrá sincronizar.',
                          )) {
                            await s.request(
                              'DELETE',
                              '/v1/members/${member['id']}',
                            );
                            if (c.mounted) Navigator.pop(c);
                          }
                        }),
                        icon: const Icon(Icons.person_remove_outlined),
                      ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
});

Future<void> exportDialog(BuildContext context, Cookbook s) =>
    guard(context, () async {
      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(s.exportData())),
      );
      final path = await FilePicker.saveFile(
        dialogTitle: 'Guardar copia del recetario',
        fileName: 'mesa-${dayKey(DateTime.now())}.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );
      if (path != null) {
        if (context.mounted) message(context, 'Exportación guardada.');
      }
    });
Future<void> importFile(BuildContext context, Cookbook s) =>
    guard(context, () async {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final bytes = (await readLimitedBytes(
        file.readAsByteStream(),
        maxBytes: 50000000,
      ));
      if (bytes.length > 50000000) throw Exception('El archivo supera 50 MB.');
      if (context.mounted &&
          await confirm(
            context,
            '¿Añadir este archivo?',
            'Se crearán copias de las recetas, del menú y de la compra. Las recetas existentes se conservan.',
          )) {
        final n = await s.importData(
          utf8.decode(bytes).replaceFirst('\uFEFF', ''),
        );
        if (context.mounted) message(context, '$n elementos importados.');
      }
    });
Future<void> trashDialog(BuildContext context, Cookbook s) async {
  await showDialog(
    context: context,
    builder: (c) => AnimatedBuilder(
      animation: s,
      builder: (c, _) => AlertDialog(
        title: const Text('Papelera'),
        content: SizedBox(
          width: 500,
          child: s.entries.where((e) => e.deleted).isEmpty
              ? const Text('La papelera está vacía.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in s.entries.where((e) => e.deleted))
                      ListTile(
                        title: Text(e.title),
                        subtitle: Text(
                          e.kind == 'recipe'
                              ? 'Receta'
                              : e.kind == 'meal'
                              ? 'Menú'
                              : 'Compra',
                        ),
                        trailing: s.editable
                            ? TextButton(
                                onPressed: () => guard(c, () => s.restore(e)),
                                child: const Text('Recuperar'),
                              )
                            : null,
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> conflictsDialog(BuildContext context, Cookbook s) async {
  await showDialog(
    context: context,
    builder: (c) => AnimatedBuilder(
      animation: s,
      builder: (c, _) => AlertDialog(
        title: const Text('Cambios por revisar'),
        content: SizedBox(
          width: 650,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text(
                'Dos dispositivos cambiaron el mismo elemento. Tu propuesta sigue guardada hasta que elijas qué conservar.',
              ),
              for (final conflict in s.conflicts)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${conflict['data']['title'] ?? conflict['data']['name'] ?? 'Elemento'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        ExpansionTile(
                          title: const Text('Comparar cambios'),
                          children: [
                            SelectableText(
                              'MI PROPUESTA\n${const JsonEncoder.withIndent('  ').convert(conflict['data'])}\n\nVERSIÓN FAMILIAR\n${const JsonEncoder.withIndent('  ').convert(conflict['server']?['data'])}',
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => guard(
                                c,
                                () => s.resolve(conflict, 'discard'),
                              ),
                              child: const Text('Conservar familiar'),
                            ),
                            if (s.editable)
                              TextButton(
                                onPressed: () =>
                                    guard(c, () => s.resolve(conflict, 'copy')),
                                child: const Text('Guardar mi copia'),
                              ),
                            if (s.editable)
                              TextButton(
                                onPressed: () => guard(c, () async {
                                  if (await confirm(
                                    c,
                                    '¿Usar tu propuesta?',
                                    'Se sustituirá la versión familiar actual. La versión anterior queda en el historial.',
                                  )) {
                                    await s.resolve(conflict, 'replace');
                                  }
                                }),
                                child: const Text('Usar mi propuesta'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> historyDialog(
  BuildContext context,
  Cookbook s,
  Entry e,
) => guard(context, () async {
  if (s.url.isEmpty) {
    throw Exception(
      'Conecta al servidor familiar para consultar versiones anteriores.',
    );
  }
  final response = await s.request('GET', '/v1/history/${e.id}');
  final list = response is List ? response : response['history'];
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Versiones anteriores'),
      content: SizedBox(
        width: 600,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (list.isEmpty)
              const Text('Todavía no hay versiones anteriores.'),
            for (final item in list)
              ExpansionTile(
                title: Text(
                  'Versión ${item['entity']['revision'] ?? ''} · ${item['at'] ?? ''}',
                ),
                children: [
                  SelectableText(
                    const JsonEncoder.withIndent('  ')
                        .convert(item['entity']['data']),
                  ),
                  if (s.editable)
                    TextButton(
                      onPressed: () => guard(c, () async {
                        if (await confirm(
                          c,
                          '¿Recuperar esta versión?',
                          'Se guardará como una nueva edición de la receta.',
                        )) {
                          await s.save(
                            e.kind,
                            Map<String, dynamic>.from(item['entity']['data']),
                            id: e.id,
                          );
                          if (c.mounted) Navigator.pop(c);
                        }
                      }),
                      child: const Text('Recuperar versión'),
                    ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
});
