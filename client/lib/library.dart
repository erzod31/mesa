import 'dart:async';

import 'package:flutter/material.dart';

import 'design.dart';
import 'brand.dart';
import 'models.dart';
import 'organization.dart';
import 'organization_widgets.dart';
import 'store.dart';
import 'timers.dart';
import 'ui.dart' show RecipeCard, Empty;

typedef EditRecipe = Future<void> Function({
  Entry? entry,
  Map<String, dynamic>? initial,
});

class RecipeLibrary extends StatefulWidget {
  const RecipeLibrary({
    super.key,
    required this.store,
    required this.onOpen,
    required this.onEdit,
    required this.wide,
    this.timers,
    this.selectedId,
    this.selectedKey,
  });
  final Cookbook store;
  final ValueChanged<Entry> onOpen;
  final EditRecipe onEdit;
  final bool wide;
  final KitchenTimers? timers;
  final String? selectedId;
  final GlobalKey? selectedKey;
  @override
  State<RecipeLibrary> createState() => _RecipeLibraryState();
}

class _RecipeLibraryState extends State<RecipeLibrary> {
  final search = TextEditingController(), exclusion = TextEditingController();
  String query = '', sort = 'title';
  String? category, catalog, tag;
  int? maxMinutes;
  bool favorites = false, compact = false;
  Cookbook get s => widget.store;

  @override
  void dispose() {
    search.dispose();
    exclusion.dispose();
    super.dispose();
  }

  Future<void> filters() async {
    var nextCategory = category, nextCatalog = catalog, nextTag = tag;
    var nextFavorites = favorites, nextCompact = compact;
    var nextMinutes = maxMinutes;
    var nextSort = sort;
    var omitted = exclusion.text;
    final categories = recipeGroups(s, 'category');
    final catalogs = recipeGroups(s, 'catalog');
    final tags = s.of('recipe').expand((e) => e.lines('tags')).toSet().toList()
      ..sort();
    final apply = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('Filtrar y ordenar'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Solo favoritas'),
                    value: nextFavorites,
                    onChanged: (v) => update(() => nextFavorites = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hasta 30 minutos'),
                    value: nextMinutes == 30,
                    onChanged: (v) => update(() => nextMinutes = v ? 30 : null),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: nextCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Todas las categorías'),
                      ),
                      for (final g in categories)
                        DropdownMenuItem(value: g.id, child: Text(g.title)),
                    ],
                    onChanged: (v) => update(() => nextCategory = v),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: nextCatalog,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Colección'),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Todas las colecciones'),
                      ),
                      for (final g in catalogs)
                        DropdownMenuItem(value: g.id, child: Text(g.title)),
                    ],
                    onChanged: (v) => update(() => nextCatalog = v),
                  ),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: nextTag,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Etiqueta'),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('Todas las etiquetas'),
                        ),
                        for (final t in tags)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (v) => update(() => nextTag = v),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: omitted,
                    onChanged: (v) => omitted = v,
                    decoration: const InputDecoration(
                      labelText: 'Omitir ingredientes',
                      hintText: 'Cebolla, cilantro…',
                      helperText: 'Filtra texto; no comprueba alergias.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: nextSort,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Ordenar por'),
                    items: const [
                      DropdownMenuItem(value: 'title', child: Text('Nombre')),
                      DropdownMenuItem(
                        value: 'time',
                        child: Text('Más rápidas'),
                      ),
                      DropdownMenuItem(
                        value: 'rating',
                        child: Text('Mejor valoradas'),
                      ),
                    ],
                    onChanged: (v) => update(() => nextSort = v!),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vista de lista'),
                    value: nextCompact,
                    onChanged: (v) => update(() => nextCompact = v),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(c, false);
                      organizeDialog(context, s);
                    },
                    icon: const Icon(Icons.folder_outlined),
                    label: const Text('Organizar categorías y colecciones'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (apply == true && mounted) {
      setState(() {
        category = nextCategory;
        catalog = nextCatalog;
        tag = nextTag;
        favorites = nextFavorites;
        compact = nextCompact;
        maxMinutes = nextMinutes;
        sort = nextSort;
        exclusion.text = omitted;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = s.of('recipe');
    final categories = recipeGroups(s, 'category'),
        catalogs = recipeGroups(s, 'catalog');
    if (!categories.any((e) => e.id == category)) category = null;
    if (!catalogs.any((e) => e.id == catalog)) catalog = null;
    final tags = all.expand((e) => e.lines('tags')).toSet().toList()..sort();
    if (!tags.contains(tag)) tag = null;
    final visible = all
        .where(
          (e) => matchesRecipe(
            e,
            s,
            query: query,
            category: category,
            catalog: catalog,
            tag: tag,
            favorites: favorites,
            maxMinutes: maxMinutes,
            exclude: exclusion.text,
          ),
        )
        .toList();
    visible.sort(
      (a, b) => switch (sort) {
        'time' =>
          (a.data['minutes'] == 0 || a.data['minutes'] == null
                  ? 100001
                  : a.data['minutes'] as int)
              .compareTo(
                b.data['minutes'] == 0 || b.data['minutes'] == null
                    ? 100001
                    : b.data['minutes'] as int,
              ),
        'rating' => (b.data['rating'] as int? ?? 0).compareTo(
          a.data['rating'] as int? ?? 0,
        ),
        _ => searchKey(a.title).compareTo(searchKey(b.title)),
      },
    );
    final padding = widget.wide ? MesaSpace.page : MesaSpace.card;
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: padding),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MesaPageHeader(
                              title: 'Tu recetario',
                              subtitle:
                                  '${visible.length} ${visible.length == 1 ? 'receta' : 'recetas'}',
                              action: TextButton.icon(
                                onPressed: filters,
                                icon: const Icon(Icons.tune_rounded, size: 20),
                                label: const Text('Filtros'),
                              ),
                            ),
                            TextField(
                              controller: search,
                              onChanged: (v) => setState(() => query = v),
                              decoration: InputDecoration(
                                hintText: 'Receta, ingredientes o notas',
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
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilterChip(
                                  label: const Text('Favoritas'),
                                  avatar: const Icon(
                                    Icons.favorite_outline_rounded,
                                    size: 18,
                                  ),
                                  selected: favorites,
                                  onSelected: (value) =>
                                      setState(() => favorites = value),
                                ),
                                FilterChip(
                                  label: const Text('Hasta 30 min'),
                                  avatar: const Icon(
                                    Icons.schedule_rounded,
                                    size: 18,
                                  ),
                                  selected: maxMinutes == 30,
                                  onSelected: (value) => setState(
                                    () => maxMinutes = value ? 30 : null,
                                  ),
                                ),
                              ],
                            ),
                            if (category != null ||
                                catalog != null ||
                                tag != null ||
                                favorites ||
                                maxMinutes != null ||
                                query.isNotEmpty ||
                                exclusion.text.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  search.clear();
                                  exclusion.clear();
                                  setState(() {
                                    category = catalog = tag = null;
                                    favorites = false;
                                    maxMinutes = null;
                                    query = '';
                                  });
                                },
                                child: const Text('Limpiar todos los filtros'),
                              ),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                    ),
                    if (visible.isEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.only(bottom: 100),
                        sliver: SliverToBoxAdapter(
                          child: Empty(
                            illustration: all.isEmpty
                                ? const MesaBrandMark(size: 72)
                                : null,
                            icon: Icons.menu_book_outlined,
                            title: all.isEmpty
                                ? 'Tu cocina empieza aquí'
                                : 'No hay recetas con esos filtros',
                            text: all.isEmpty
                                ? 'Crea tu primera receta personal\ncon texto y fotos propias.'
                                : 'Prueba otro ingrediente o limpia los filtros.',
                          ),
                        ),
                      )
                    else if (compact)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(padding, 0, padding, 100),
                        sliver: SliverList.builder(
                          itemCount: visible.length,
                          itemBuilder: (c, i) => Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: const Icon(Icons.restaurant_menu),
                              title: Text(visible[i].title),
                              subtitle: Text(
                                '${visible[i].data['minutes'] == null || visible[i].data['minutes'] == 0 ? 'Tiempo pendiente' : '${visible[i].data['minutes']} min'} · ${recipeYieldText(visible[i].data)}',
                              ),
                              trailing: IconButton(
                                tooltip: 'Favorita',
                                icon: Icon(
                                  s.favorite(visible[i].id)
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                ),
                                onPressed: () => s.toggleFavorite(visible[i]),
                              ),
                              onTap: () => widget.onOpen(visible[i]),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(padding, 0, padding, 100),
                        sliver: SliverLayoutBuilder(
                          builder: (c, bounds) => SliverGrid.builder(
                            itemCount: visible.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: bounds.crossAxisExtent < 600
                                      ? (bounds.crossAxisExtent >= 400 &&
                                                MediaQuery.textScalerOf(context)
                                                        .scale(17) <=
                                                    22
                                            ? 2
                                            : 1)
                                      : (bounds.crossAxisExtent / 250)
                                            .floor()
                                            .clamp(2, 4),
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: 16,
                                  mainAxisExtent:
                                      (bounds.crossAxisExtent < 600
                                          ? 280
                                          : 300) +
                                      (MediaQuery.textScalerOf(context)
                                                  .scale(17) -
                                              17) *
                                          5,
                                ),
                            itemBuilder: (c, i) => RecipeCard(
                              key: visible[i].id == widget.selectedId &&
                                      widget.selectedKey != null
                                  ? widget.selectedKey
                                  : ValueKey('recipe:${visible[i].id}'),
                              entry: visible[i],
                              favorite: s.favorite(visible[i].id),
                              onFavorite: () => s.toggleFavorite(visible[i]),
                              onTap: () => widget.onOpen(visible[i]),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
