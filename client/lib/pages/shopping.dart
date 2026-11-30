part of '../pages.dart';

class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key, required this.store});
  final Cookbook store;
  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage> {
  bool showChecked = true;
  final name = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final items = s.of('shopping')
      ..sort((a, b) {
        final check = (a.data['checked'] == true ? 1 : 0).compareTo(
          b.data['checked'] == true ? 1 : 0,
        );
        return check != 0
            ? check
            : '${a.data['section'] ?? ''} ${a.title}'.compareTo(
                '${b.data['section'] ?? ''} ${b.title}',
              );
      });
    final checked = items.where((e) => e.data['checked'] == true).length;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        24,
        MesaSpace.inset(MediaQuery.sizeOf(context).width),
        80,
      ),
      children: [
        MesaPageHeader(
          title: 'Lista de compra',
          subtitle:
              '${items.length - checked} por comprar · $checked comprados',
        ),
        if (items.isNotEmpty) ...[
          LinearProgressIndicator(
            value: checked / items.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 20),
        ],
        if (s.editable)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: name,
                  onSubmitted: (_) => add(),
                  decoration: const InputDecoration(
                    labelText: 'Añadir un producto',
                    hintText: 'Leche, 2 litros',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Añadir producto',
                onPressed: add,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        if (checked > 0)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar comprados'),
            value: showChecked,
            onChanged: (v) => setState(() => showChecked = v),
          ),
        if (checked > 0 && s.editable)
          TextButton(
            onPressed: () => guard(context, () async {
              if (await confirm(
                context,
                '¿Retirar productos comprados?',
                'Se moverán a la papelera.',
              )) {
                for (final e in items.where((e) => e.data['checked'] == true)) {
                  await s.delete(e);
                }
              }
            }),
            child: const Text('Retirar comprados'),
          ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 45),
            child: Empty(
              icon: Icons.shopping_bag_outlined,
              title: 'Todo listo para empezar',
              text: 'Añade productos o lleva los ingredientes\nde una receta a la lista.',
            ),
          ),
        for (final e in items.where(
          (e) => showChecked || e.data['checked'] != true,
        ))
          Card(
            child: Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    value: e.data['checked'] == true,
                    onChanged: s.editable
                        ? (v) => guard(
                            context,
                            () => s.save(
                              'shopping',
                              {'checked': v == true},
                              id: e.id,
                              action: 'check',
                            ),
                          )
                        : null,
                    title: Text(
                      e.title,
                      style: TextStyle(
                        decoration: e.data['checked'] == true
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: '${e.data['recipe_title'] ?? ''}'.isEmpty
                        ? null
                        : Text(e.data['recipe_title']),
                  ),
                ),
                if (s.editable)
                  IconButton(
                    tooltip: 'Quitar producto',
                    onPressed: () => guard(context, () => s.delete(e)),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void add() => guard(context, () async {
    if (name.text.trim().isEmpty) return;
    if (name.text.length > 1000) throw Exception('Usa un nombre más corto.');
    await widget.store.save('shopping', {
      'name': name.text.trim(),
      'checked': false,
      'section': 'Otros',
    });
    name.clear();
  });
}

