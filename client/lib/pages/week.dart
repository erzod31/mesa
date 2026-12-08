part of '../pages.dart';

class WeekPage extends StatefulWidget {
  const WeekPage({super.key, required this.store});
  final Cookbook store;
  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  late DateTime monday;
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        24,
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        80,
      ),
      children: [
        const MesaPageHeader(
          title: 'Menú semanal',
          subtitle: 'Organiza lo que vais a cocinar',
        ),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => setState(
                  () => monday = monday.subtract(const Duration(days: 7)),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${monday.day}/${monday.month} – ${monday.add(const Duration(days: 6)).day}/${monday.add(const Duration(days: 6)).month}/${monday.year}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: () => setState(
                  () => monday = monday.add(const Duration(days: 7)),
                ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (s.editable)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => guard(context, () async {
                var count = 0;
                for (final meal
                    in s
                        .of('meal')
                        .where(
                          (e) =>
                              e.data['date'].compareTo(dayKey(monday)) >= 0 &&
                              e.data['date'].compareTo(
                                    dayKey(
                                      monday.add(const Duration(days: 6)),
                                    ),
                                  ) <=
                                  0,
                        )) {
                  final recipe = s.get(meal.data['recipe_id'] ?? '');
                  if (recipe != null && !recipe.deleted) {
                    await addIngredients(
                      s,
                      recipe,
                      (meal.data['servings'] as num? ??
                              recipe.data['servings'] ??
                              4)
                          .toDouble(),
                      'meal:${meal.id}',
                    );
                    count++;
                  }
                }
                if (context.mounted) {
                  message(
                    context,
                    'Ingredientes de $count platos añadidos. Los repetidos se conservan como líneas separadas.',
                  );
                }
              }),
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('Añadir semana a la compra'),
            ),
          ),
        for (var i = 0; i < 7; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weekdays[i]} · ${monday.add(Duration(days: i)).day}/${monday.add(Duration(days: i)).month}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (s.editable)
                    TextButton.icon(
                      onPressed: () => planDialog(
                        context,
                        s,
                        date: monday.add(Duration(days: i)),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Añadir plato'),
                    ),
                  for (final slot in ['Comida', 'Cena']) ...[
                    for (final meal
                        in s
                            .of('meal')
                            .where(
                              (e) =>
                                  e.data['date'] ==
                                      dayKey(monday.add(Duration(days: i))) &&
                                  e.data['slot'] == slot,
                            ))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          slot == 'Comida'
                              ? Icons.light_mode_outlined
                              : Icons.nightlight_outlined,
                        ),
                        title: Text('${meal.data['title']}'),
                        subtitle: Text(
                          '$slot · ${meal.data['servings'] ?? 4} raciones',
                        ),
                        trailing: s.editable
                            ? IconButton(
                                tooltip: 'Quitar plato',
                                onPressed: () => guard(context, () async {
                                  if (await confirm(
                                    context,
                                    '¿Quitar del menú?',
                                    'Los ingredientes ya añadidos a la compra se conservan para que puedas revisarlos.',
                                  )) {
                                    await s.delete(meal);
                                  }
                                }),
                                icon: const Icon(Icons.remove_circle_outline),
                              )
                            : null,
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Future<void> planDialog(
  BuildContext context,
  Cookbook s, {
  Entry? recipe,
  double? portions,
  DateTime? date,
  String slot = 'Comida',
}) async {
  final recipes = s.of('recipe')..sort((a, b) => a.title.compareTo(b.title));
  if (recipes.isEmpty) {
    message(context, 'Guarda una receta antes de preparar tu menú.');
    return;
  }
  var selected = recipe ?? recipes.first;
  var day = date ?? DateTime.now();
  var period = slot;
  final n = TextEditingController(
    text: '${portions ?? selected.data['servings'] ?? 4}',
  );
  await showDialog(
    context: context,
    builder: (c) => ManagedDialogBuilder(
      controllers: [n],
      builder: (c, set) => AlertDialog(
        title: const Text('Añadir al menú'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected.id,
                isExpanded: true,
                items: recipes
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.id,
                        child: Text(e.title, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (id) =>
                    set(() => selected = recipes.firstWhere((e) => e.id == id)),
                decoration: const InputDecoration(labelText: 'Receta'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: c,
                    initialDate: day,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (c.mounted && picked != null) set(() => day = picked);
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(dayKey(day)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: period,
                items: ['Comida', 'Cena']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => set(() => period = v!),
                decoration: const InputDecoration(labelText: 'Momento'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: n,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Raciones'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => guard(c, () async {
              final servings = double.tryParse(n.text.replaceAll(',', '.'));
              if (servings == null || servings <= 0 || servings > 10000) {
                throw Exception('Revisa las raciones.');
              }
              await s.save('meal', {
                'recipe_id': selected.id,
                'title': selected.title,
                'date': dayKey(day),
                'slot': period,
                'servings': servings,
              });
              if (c.mounted && ModalRoute.of(c)?.isCurrent == true) {
                Navigator.pop(c);
              }
            }),
            child: const Text('Añadir'),
          ),
        ],
      ),
    ),
  );
}

