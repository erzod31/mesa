part of '../pages.dart';

class RecipeView extends StatefulWidget {
  const RecipeView({
    super.key,
    required this.store,
    required this.timers,
    required this.id,
    required this.onEdit,
    this.onClose,
    this.onExpand,
    this.expanded = false,
  });
  final Cookbook store;
  final KitchenTimers timers;
  final String id;
  final VoidCallback onEdit;
  final VoidCallback? onClose;
  final VoidCallback? onExpand;
  final bool expanded;
  @override
  State<RecipeView> createState() => _RecipeViewState();
}

class _RecipeViewState extends State<RecipeView> {
  double? portions;
  bool originalMeasures = false;
  final scroll = ScrollController();
  final ingredientKey = GlobalKey(), preparationKey = GlobalKey();
  final prepared = <int>{};

  @override
  void didUpdateWidget(covariant RecipeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.store != widget.store) {
      portions = null;
      originalMeasures = false;
      prepared.clear();
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void jump(GlobalKey key) {
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 250),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (c, _) {
      final stored = widget.store.get(widget.id);
      if (stored == null || stored.deleted) {
        return const Empty(
          icon: Icons.menu_book,
          title: 'Receta en la papelera',
          text: 'Puedes recuperarla desde Mi espacio.',
        );
      }
      final e = stored;
      final s = widget.store;
      final base = (e.data['servings'] as num? ?? 4).toDouble();
      final n = portions ?? base;
      final ingredients = presentedIngredients(
        e.data,
        n / base,
        originalMeasures: originalMeasures,
      );
      final steps = recipeDisplayLines(
        e.data,
        'steps',
        originalMeasures: originalMeasures,
      );
      void cook() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CookingPage(
            store: s,
            timers: widget.timers,
            recipe: e,
            portions: n,
            initialChecked: prepared,
          ),
        ),
      );
      void buy() => guard(context, () async {
        await addIngredients(s, e, n, 'recipe:${e.id}');
        if (context.mounted) {
          message(context, 'Ingredientes añadidos a Compra.');
        }
      });
      final ingredientSection = RecipeSection(
        key: ingredientKey,
        title: 'Ingredientes',
        icon: Icons.checklist,
        trailing: Text(
          '${prepared.where((i) => i < ingredients.length).length}/${ingredients.length} preparados',
        ),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(recipeYieldUnit(e.data)),
              IconButton(
                tooltip: 'Menos ${recipeYieldUnit(e.data)}',
                onPressed: n > 1
                    ? () => setState(() => portions = n - 1)
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '${n == n.roundToDouble() ? n.toInt() : n}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                tooltip: 'Más ${recipeYieldUnit(e.data)}',
                onPressed: n < 10000
                    ? () => setState(() => portions = n + 1)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
              if (n != base)
                TextButton(
                  onPressed: () => setState(() => portions = null),
                  child: const Text('Restablecer'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Marca los ingredientes preparados.',
            style: TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < ingredients.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                ingredients[i],
                style: TextStyle(
                  fontSize: 17,
                  height: 1.5,
                  decoration: prepared.contains(i)
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              value: prepared.contains(i),
              onChanged: (value) => setState(() {
                if (value == true) {
                  prepared.add(i);
                } else {
                  prepared.remove(i);
                }
              }),
            ),
          ],
        ],
      );
      final preparationSection = RecipeSection(
        key: preparationKey,
        title: 'Preparación',
        icon: Icons.restaurant_menu,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  foregroundColor: Theme.of(context)
                      .colorScheme
                      .onSecondaryContainer,
                  child: Text('${i + 1}', style: const TextStyle(fontSize: 14)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SelectableText(
                    steps[i],
                    style: const TextStyle(fontSize: 17, height: 1.65),
                  ),
                ),
              ],
            ),
          ],
          if (steps.isEmpty)
            const Text('Añade los pasos desde Editar para empezar a cocinar.'),
        ],
      );
      return LayoutBuilder(
        builder: (context, bounds) {
          final inset = MesaSpace.inset(bounds.maxWidth);
          final promoteBuy =
              s.editable &&
              bounds.maxWidth >= 700 &&
              MediaQuery.textScalerOf(context).scale(17) <= 22;
          final promoteEdit =
              s.editable &&
              bounds.maxWidth >= 1000 &&
              MediaQuery.textScalerOf(context).scale(17) <= 22;
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
                child: Material(
                  borderRadius: BorderRadius.circular(28),
                  color: Theme.of(context).colorScheme.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            textStyle: const TextStyle(
                              fontFamily: 'Segoe UI',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => jump(ingredientKey),
                          icon: bounds.maxWidth >= 400
                              ? const Icon(Icons.checklist_rounded, size: 18)
                              : null,
                          label: const Text('Ver ingredientes'),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            textStyle: const TextStyle(
                              fontFamily: 'Segoe UI',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => jump(preparationKey),
                          icon: bounds.maxWidth >= 400
                              ? const Icon(
                                  Icons.format_list_numbered_rounded,
                                  size: 18,
                                )
                              : null,
                          label: const Text('Ver preparación'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scroll,
                  child: ReadingWidth(
                    child: Padding(
                      padding: EdgeInsets.all(inset),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    e.title,
                                    style: const TextStyle(
                                      fontSize: 28,
                                      height: 1.2,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              if (widget.onExpand != null)
                                IconButton(
                                  tooltip: widget.expanded
                                      ? 'Volver al recetario'
                                      : 'Ampliar receta',
                                  onPressed: widget.onExpand,
                                  icon: Icon(
                                    widget.expanded
                                        ? Icons.close_fullscreen
                                        : Icons.open_in_full,
                                  ),
                                ),
                              if (widget.onClose != null)
                                IconButton(
                                  tooltip: 'Cerrar receta',
                                  onPressed: widget.onClose,
                                  icon: const Icon(Icons.close),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${(e.data['minutes'] as int? ?? 0) > 0 ? "${e.data['minutes']} min · " : ""}${recipeYieldText(e.data)}${(e.data['rating'] as int? ?? 0) > 0 ? " · ${e.data['rating']}/5" : ""}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          PhotoGallery(
                            photos: recipePhotos(e.data),
                            cover: coverIndex(e.data) < 0
                                ? 0
                                : coverIndex(e.data),
                          ),
                          const SizedBox(height: 16),
                          if (missingQuantities(e.data).isNotEmpty) ...[
                            const SizedBox(height: 24),
                            RecipeSection(
                              title: 'Cantidades pendientes',
                              icon: Icons.info_outline,
                              children: [
                                Text(missingQuantities(e.data).join(', ')),
                                if (s.editable)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: widget.onEdit,
                                      child: const Text(
                                        'Completar cantidades',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (e.lines('category_ids').isNotEmpty ||
                              e.lines('catalog_ids').isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final type in ['category', 'catalog'])
                                  for (final group
                                      in recipeGroups(s, type).where(
                                        (g) => e
                                            .lines(groupField(type))
                                            .contains(g.id),
                                      ))
                                    Chip(label: Text(group.title)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 24),
                          if (bounds.maxWidth >= 900)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 4, child: ingredientSection),
                                const SizedBox(width: 24),
                                Expanded(flex: 6, child: preparationSection),
                              ],
                            )
                          else ...[
                            ingredientSection,
                            const SizedBox(height: 24),
                            preparationSection,
                          ],
                          const SizedBox(height: 24),
                          RecipeOptions(
                            data: e.data,
                            originalMeasures: originalMeasures,
                            onMeasuresChanged: (value) =>
                                setState(() => originalMeasures = value),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                color: Theme.of(context).colorScheme.surface,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: inset,
                      vertical: 12,
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: steps.isEmpty ? null : cook,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Paso a paso'),
                        ),
                        if (promoteBuy)
                          OutlinedButton.icon(
                            onPressed: ingredients.isEmpty ? null : buy,
                            icon: const Icon(Icons.shopping_bag_outlined),
                            label: const Text('A la compra'),
                          ),
                        if (promoteEdit)
                          TextButton.icon(
                            onPressed: widget.onEdit,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Editar'),
                          ),
                        MesaActionMenuButton(
                          title: 'Acciones de receta',
                          label: 'Más acciones',
                          tooltip: 'Más opciones de receta',
                          onSelected: (value) async {
                            if (value == 'edit') widget.onEdit();
                            if (value == 'favorite') {
                              await s.toggleFavorite(e);
                              return;
                            }
                            if (value == 'buy') buy();
                            if (value == 'plan') {
                              await planDialog(
                                context,
                                s,
                                recipe: e,
                                portions: n,
                              );
                              return;
                            }
                            if (value == 'history') {
                              await historyDialog(context, s, e);
                            }
                            if (value == 'delete' && context.mounted) {
                              await guard(context, () async {
                                if (await confirm(
                                  context,
                                  '¿Mover a la papelera?',
                                  'La receta se podrá recuperar en Mi espacio.',
                                )) {
                                  await s.delete(e);
                                }
                              });
                            }
                          },
                          actions: [
                            if (s.editable && !promoteBuy)
                              MesaMenuAction(
                                id: 'buy',
                                label: 'A la compra',
                                icon: Icons.shopping_bag_outlined,
                                group: 'Organizar',
                                enabled: ingredients.isNotEmpty,
                              ),
                            if (s.editable)
                              const MesaMenuAction(
                                id: 'plan',
                                label: 'Planificar',
                                icon: Icons.calendar_month_outlined,
                                group: 'Organizar',
                              ),
                            if (s.editable && !promoteEdit)
                              const MesaMenuAction(
                                id: 'edit',
                                label: 'Editar',
                                icon: Icons.edit_outlined,
                                group: 'Receta',
                              ),
                            MesaMenuAction(
                              id: 'favorite',
                              label: s.favorite(e.id)
                                  ? 'Quitar de favoritas'
                                  : 'Añadir a favoritas',
                              icon: Icons.favorite_outline,
                              group: 'Receta',
                            ),
                            const MesaMenuAction(
                              id: 'history',
                              label: 'Historial',
                              icon: Icons.history,
                              group: 'Consulta',
                            ),
                            if (s.editable)
                              const MesaMenuAction(
                                id: 'delete',
                                label: 'Mover a la papelera',
                                icon: Icons.delete_outline,
                                group: 'Papelera',
                                destructive: true,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> addIngredients(
  Cookbook s,
  Entry recipe,
  double portions,
  String source,
) async {
  final base = (recipe.data['servings'] as num? ?? 4).toDouble();
  final lines = recipe.lines('ingredients');
  for (var i = 0; i < lines.length; i++) {
    final id = '$source:$i';
    final old = s.get(id);
    if (old != null && !old.deleted) continue;
    await s.save('shopping', {
      'name': presentedIngredients(recipe.data, portions / base)[i],
      'checked': false,
      'section': 'Ingredientes',
      'source': source,
      'recipe_title': recipe.title,
    }, id: id);
  }
}

