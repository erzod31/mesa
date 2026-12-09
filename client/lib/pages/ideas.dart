part of '../pages.dart';

const ideaStatuses = <String, String>{
  'idea': 'Idea',
  'probada': 'Probada',
  'descartada': 'Descartada',
};

/// External recipe links collected as ideas. Mesa never imports or downloads
/// them: the card stores the address, notes and classification, and the browser
/// opens it on request.
class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key, required this.store});
  final Cookbook store;
  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> {
  final search = TextEditingController();
  String query = '', status = 'todas';
  String? category;

  Cookbook get s => widget.store;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_storeChanged);
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_storeChanged);
    search.dispose();
    super.dispose();
  }

  String site(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.replaceFirst(RegExp(r'^www\.'), '');
  }

  List<Entry> visible(List<Entry> links) {
    final term = searchKey(query.trim());
    final result = links.where((entry) {
      final data = entry.data;
      if (status != 'todas' && (data['status'] ?? 'idea') != status) {
        return false;
      }
      if (category != null &&
          !List<String>.from(
            data['category_ids'] ?? const [],
          ).contains(category)) {
        return false;
      }
      if (term.isEmpty) return true;
      final haystack = searchKey(
        [
          entry.title,
          '${data['url'] ?? ''}',
          '${data['notes'] ?? ''}',
          ...List<String>.from(data['tags'] ?? const []),
        ].join(' '),
      );
      return haystack.contains(term);
    }).toList();
    result.sort((a, b) {
      final byDate = '${b.data['added'] ?? ''}'.compareTo(
        '${a.data['added'] ?? ''}',
      );
      return byDate != 0 ? byDate : searchKey(a.title).compareTo(searchKey(b.title));
    });
    return result;
  }

  Future<void> open(String url) async {
    try {
      await const MethodChannel(
        'mesa/native',
      ).invokeMethod<void>('openUrl', url);
    } on PlatformException catch (error) {
      if (mounted) {
        message(context, error.message ?? 'No se pudo abrir el enlace.');
      }
    } on MissingPluginException {
      if (mounted) {
        message(context, 'No se pudo abrir el enlace en este dispositivo.');
      }
    }
  }

  Future<void> copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) message(context, 'Enlace copiado.');
  }

  Future<void> setStatus(Entry entry, String value) => guard(context, () async {
    await s.save('link', {...entry.copyData(), 'status': value}, id: entry.id);
  });

  Future<void> remove(Entry entry) => guard(context, () async {
    if (await confirm(
      context,
      '¿Quitar este enlace?',
      'Se moverá a la papelera y podrás recuperarlo.',
    )) {
      await s.delete(entry);
    }
  });

  Future<void> edit([Entry? entry]) async {
    final data = entry?.copyData() ?? <String, dynamic>{};
    final url = TextEditingController(text: '${data['url'] ?? ''}');
    final title = TextEditingController(text: '${data['title'] ?? ''}');
    final notes = TextEditingController(text: '${data['notes'] ?? ''}');
    final tags = TextEditingController(
      text: List<String>.from(data['tags'] ?? const []).join(', '),
    );
    final selected = Set<String>.from(data['category_ids'] ?? const []);
    final categories = recipeGroups(s, 'category');
    String? error;
    var busy = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, set) => AlertDialog(
          title: Text(entry == null ? 'Guardar enlace' : 'Editar enlace'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Mesa guarda el enlace y tus notas; la receta se lee en el navegador.',
                          style: TextStyle(fontSize: 13, height: 1.4),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData('text/plain');
                          final value = clip?.text?.trim() ?? '';
                          if (value.isEmpty) return;
                          url.text = value;
                          if (title.text.trim().isEmpty) {
                            title.text = site(value);
                          }
                        },
                        icon: const Icon(Icons.content_paste, size: 18),
                        label: const Text('Pegar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: url,
                    keyboardType: TextInputType.url,
                    autofocus: entry == null,
                    decoration: const InputDecoration(
                      labelText: 'Enlace',
                      hintText: 'https://…',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: title,
                    decoration: const InputDecoration(
                      labelText: 'Título (opcional)',
                      hintText: 'Se usará el nombre del sitio si lo dejas vacío',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notes,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Notas e ideas',
                      hintText: 'Qué quieres probar, para qué ocasión…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tags,
                    decoration: const InputDecoration(
                      labelText: 'Etiquetas',
                      hintText: 'Postres, Para el domingo',
                    ),
                  ),
                  if (categories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(top: 4),
                      initiallyExpanded: selected.isNotEmpty,
                      leading: const Icon(Icons.folder_outlined),
                      title: const Text('Clasificar en categorías'),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final group in categories)
                                FilterChip(
                                  label: Text(group.title),
                                  selected: selected.contains(group.id),
                                  onSelected: (value) {
                                    set(() {
                                      if (value) {
                                        selected.add(group.id);
                                      } else {
                                        selected.remove(group.id);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      final raw = url.text.trim();
                      final uri = Uri.tryParse(raw);
                      if (uri == null ||
                          uri.scheme != 'https' ||
                          uri.host.isEmpty ||
                          uri.userInfo.isNotEmpty) {
                        set(
                          () => error =
                              'Usa un enlace completo que empiece por https://',
                        );
                        return;
                      }
                      set(() => busy = true);
                      try {
                        final host = uri.host.replaceFirst(
                          RegExp(r'^www\.'),
                          '',
                        );
                        final value = <String, dynamic>{
                          ...data,
                          'title': title.text.trim().isEmpty
                              ? host
                              : title.text.trim(),
                          'url': raw,
                          'notes': notes.text.trim(),
                          'tags': tags.text
                              .split(',')
                              .map((x) => x.trim())
                              .where((x) => x.isNotEmpty)
                              .toList(),
                          'category_ids': selected.toList(),
                          'status': data['status'] ?? 'idea',
                          'added':
                              data['added'] ?? DateTime.now().toIso8601String(),
                        };
                        await s.save('link', value, id: entry?.id);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (failure) {
                        set(() {
                          busy = false;
                          error = '$failure'.replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(busy ? 'Guardando…' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) message(context, 'Enlace guardado.');
  }

  @override
  Widget build(BuildContext context) {
    final links = s.of('link');
    final categories = recipeGroups(s, 'category');
    final usedCategoryIds = {
      for (final entry in links)
        ...List<String>.from(entry.data['category_ids'] ?? const []),
    };
    final usedCategories = [
      for (final group in categories)
        if (usedCategoryIds.contains(group.id)) group,
    ];
    if (category != null && !usedCategoryIds.contains(category)) {
      category = null;
    }
    final ideas = links
        .where((e) => (e.data['status'] ?? 'idea') == 'idea')
        .length;
    final filtered = visible(links);
    final categoryNames = {
      for (final group in categories) group.id: group.title,
    };
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) => LayoutBuilder(
        builder: (context, bounds) {
        final inset = MesaSpace.inset(bounds.maxWidth);
        final add = bounds.maxWidth < 560
            ? IconButton.filledTonal(
                tooltip: 'Añadir enlace',
                onPressed: () => edit(),
                icon: const Icon(Icons.add_link),
              )
            : FilledButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add_link),
                label: const Text('Añadir enlace'),
              );
        return ListView(
          padding: EdgeInsets.fromLTRB(inset, 24, inset, 80),
          children: [
            MesaPageHeader(
              title: 'Ideas de recetas',
              subtitle:
                  '${links.length} ${links.length == 1 ? 'enlace guardado' : 'enlaces guardados'} · $ideas por probar',
              action: add,
            ),
            TextField(
              controller: search,
              onChanged: (value) => setState(() => query = value),
              decoration: InputDecoration(
                hintText: 'Busca título, sitio, notas o etiquetas',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          search.clear();
                          setState(() => query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in [
                  const MapEntry('todas', 'Todas'),
                  ...ideaStatuses.entries,
                ])
                  FilterChip(
                    label: Text(entry.value),
                    selected: status == entry.key,
                    onSelected: (_) => setState(() => status = entry.key),
                  ),
              ],
            ),
            if (usedCategories.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Todas las categorías'),
                    selected: category == null,
                    onSelected: (_) => setState(() => category = null),
                  ),
                  for (final group in usedCategories)
                    FilterChip(
                      label: Text(group.title),
                      selected: category == group.id,
                      onSelected: (value) => setState(
                        () => category = value ? group.id : null,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            if (visible(links).isEmpty)
              Empty(
                icon: Icons.lightbulb_outline_rounded,
                title: links.isEmpty
                    ? 'Guarda enlaces para inspirarte'
                    : 'No hay ideas con esos filtros',
                text: links.isEmpty
                    ? 'Copia la dirección de una receta que te guste,\n'
                          'guárdala aquí y clasifícala con etiquetas.'
                    : 'Prueba otra búsqueda, categoría o estado.',
                action: links.isEmpty
                    ? FilledButton.icon(
                        onPressed: () => edit(),
                        icon: const Icon(Icons.add_link),
                        label: const Text('Guardar el primer enlace'),
                      )
                    : null,
              )
            else
              for (final entry in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: IdeaLinkCard(
                    entry: entry,
                    categoryNames: categoryNames,
                    onOpen: () => open('${entry.data['url']}'),
                    onEdit: () => edit(entry),
                    onCopy: () => copy('${entry.data['url']}'),
                    onStatus: (value) => setStatus(entry, value),
                    onDelete: () => remove(entry),
                  ),
                ),
          ],
        );
      },
      ),
    );
  }
}

class IdeaLinkCard extends StatelessWidget {
  const IdeaLinkCard({
    super.key,
    required this.entry,
    required this.categoryNames,
    required this.onOpen,
    required this.onEdit,
    required this.onCopy,
    required this.onStatus,
    required this.onDelete,
  });
  final Entry entry;
  final Map<String, String> categoryNames;
  final VoidCallback onOpen, onEdit, onCopy, onDelete;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final data = entry.data;
    final status = '${data['status'] ?? 'idea'}';
    final tags = List<String>.from(data['tags'] ?? const []);
    final categories = [
      for (final id in List<String>.from(data['category_ids'] ?? const []))
        if (categoryNames[id] != null) categoryNames[id]!,
    ];
    final notes = '${data['notes'] ?? ''}'.trim();
    final host = (Uri.tryParse('${data['url'] ?? ''}')?.host ?? '')
        .replaceFirst(RegExp(r'^www\.'), '');
    return MesaInteractiveCard(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: colors.primaryContainer,
              child: Icon(Icons.link, color: colors.onPrimaryContainer),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            decoration: status == 'descartada'
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IdeaStatusPill(status: status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    host,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.45),
                    ),
                  ],
                  if (tags.isNotEmpty || categories.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final category in categories)
                          _SmallTag(category, icon: Icons.folder_outlined),
                        for (final tag in tags) _SmallTag(tag),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!compact) ...[
              IconButton(
                tooltip: 'Abrir enlace',
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new),
              ),
              IconButton(
                tooltip: 'Editar',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
            PopupMenuButton<String>(
              tooltip: 'Más acciones',
              onSelected: (value) {
                if (value == 'open') {
                  onOpen();
                } else if (value == 'edit') {
                  onEdit();
                } else if (value.startsWith('status:')) {
                  onStatus(value.substring(7));
                } else if (value == 'copy') {
                  onCopy();
                } else if (value == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (context) => [
                if (compact) ...[
                  const PopupMenuItem(
                    value: 'open',
                    child: Text('Abrir enlace'),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Editar enlace'),
                  ),
                  const PopupMenuDivider(),
                ],
                for (final option in ideaStatuses.entries)
                  if (option.key != status)
                    PopupMenuItem(
                      value: 'status:${option.key}',
                      child: Text('Marcar como ${option.value.toLowerCase()}'),
                    ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'copy',
                  child: Text('Copiar enlace'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Mover a la papelera'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class IdeaStatusPill extends StatelessWidget {
  const IdeaStatusPill({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      'probada' => (colors.secondaryContainer, colors.onSecondaryContainer),
      'descartada' => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
      _ => (colors.primaryContainer, colors.onPrimaryContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        ideaStatuses[status] ?? ideaStatuses['idea']!,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}

class _SmallTag extends StatelessWidget {
  const _SmallTag(this.label, {this.icon});
  final String label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: .6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: colors.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
