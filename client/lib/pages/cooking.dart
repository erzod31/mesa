part of '../pages.dart';

class CookingPage extends StatefulWidget {
  const CookingPage({
    super.key,
    required this.store,
    this.timers,
    required this.recipe,
    required this.portions,
    this.initialChecked = const {},
  });
  final Cookbook store;
  final KitchenTimers? timers;
  final Entry recipe;
  final double portions;
  final Set<int> initialChecked;
  @override
  State<CookingPage> createState() => _CookingPageState();
}

class _CookingPageState extends State<CookingPage> {
  int step = 0;
  final scroll = ScrollController();
  Set<int> checked = {};
  bool awake = true;
  bool originalMeasures = false;
  String get key => 'cooking:${widget.recipe.id}';
  @override
  void initState() {
    super.initState();
    checked = {...widget.initialChecked};
    try {
      final saved = jsonDecode(widget.store.prefs[key] ?? '{}');
      if (saved['revision'] == widget.recipe.revision &&
          (saved['steps'] == null ||
              saved['steps'] == jsonEncode(widget.recipe.lines('steps'))) &&
          widget.recipe.lines('steps').isNotEmpty) {
        step = (saved['step'] as int? ?? 0).clamp(
          0,
          widget.recipe.lines('steps').length - 1,
        );
        checked = {
          ...Set<int>.from(saved['checked'] ?? []),
          ...widget.initialChecked,
        };
      }
    } catch (_) {}
    KitchenTimers.awake(true);
  }

  void persist() {
    widget.store.preference(
      key,
      jsonEncode({
        'revision': widget.recipe.revision,
        'steps': jsonEncode(widget.recipe.lines('steps')),
        'step': step,
        'checked': checked.toList(),
      }),
    );
  }

  void selectStep(int value) {
    setState(() => step = value);
    if (scroll.hasClients) scroll.jumpTo(0);
    persist();
  }

  Future<void> stepIndex(List<String> steps) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Todos los pasos'),
        content: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(c).height * .55,
          child: ListView.builder(
            itemCount: steps.length,
            itemBuilder: (c, i) => ListTile(
              selected: i == step,
              leading: Text('${i + 1}'),
              title: Text(
                steps[i],
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.pop(c, i),
            ),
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
    if (chosen != null && mounted) selectStep(chosen);
  }

  @override
  void dispose() {
    KitchenTimers.awake(false);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = recipeDisplayLines(
      widget.recipe.data,
      'steps',
      originalMeasures: originalMeasures,
    );
    final base = (widget.recipe.data['servings'] as num? ?? 4).toDouble();
    final ingredients = presentedIngredients(
      widget.recipe.data,
      widget.portions / base,
      originalMeasures: originalMeasures,
    );
    final timers = widget.timers;
    if (steps.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Paso a paso')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Esta receta todavía no tiene instrucciones. Completa la preparación para cocinar paso a paso.',
          ),
        ),
      );
    }
    step = step.clamp(0, steps.length - 1);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paso a paso'),
        actions: [
          IconButton(
            tooltip: 'Ver todos los pasos',
            onPressed: () => stepIndex(steps),
            icon: const Icon(Icons.format_list_numbered),
          ),
          IconButton(
            tooltip: originalMeasures
                ? 'Usar medidas europeas'
                : 'Ver medidas originales',
            onPressed: () =>
                setState(() => originalMeasures = !originalMeasures),
            icon: const Icon(Icons.straighten),
          ),
          IconButton(
            tooltip: awake
                ? 'Permitir apagar pantalla'
                : 'Mantener pantalla encendida',
            onPressed: () {
              setState(() => awake = !awake);
              KitchenTimers.awake(awake);
            },
            icon: Icon(awake ? Icons.light_mode : Icons.bedtime_outlined),
          ),
        ],
      ),
      bottomNavigationBar: Material(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ReadingWidth(
              maxWidth: 900,
              child: OverflowBar(
                spacing: 12,
                overflowSpacing: 12,
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: step == 0
                        ? null
                        : () {
                            selectStep(step - 1);
                          },
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Anterior'),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      if (step < steps.length - 1) {
                        selectStep(step + 1);
                      } else {
                        step = 0;
                        checked.clear();
                        persist();
                        message(
                          context,
                          timers != null && timers.items.isNotEmpty
                              ? '¡Receta terminada! Tus temporizadores siguen activos.'
                              : '¡Receta terminada!',
                        );
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(
                      step == steps.length - 1 ? 'Terminar' : 'Siguiente',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                widget.recipe.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Text(
                'PASO ${step + 1} DE ${steps.length}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 18),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AnimatedSwitcher(
                    duration: MesaMotion.duration(context),
                    child: Text(
                      steps[step],
                      key: ValueKey(step),
                      style: const TextStyle(fontSize: 28, height: 1.5),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: (step + 1) / steps.length,
                minHeight: 6,
                borderRadius: BorderRadius.circular(8),
              ),
              if (timers != null && stepMinutes(steps[step]).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final minutes in stepMinutes(steps[step]))
                        ActionChip(
                          avatar: const Icon(Icons.timer_outlined, size: 18),
                          label: Text('Temporizador · $minutes min'),
                          onPressed: () => timerDialog(
                            context,
                            timers,
                            initialMinutes: minutes,
                            initialName:
                                '${widget.recipe.title} · paso ${step + 1}',
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              if (timers != null)
                OutlinedButton.icon(
                  onPressed: () => timerDialog(context, timers),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Temporizadores'),
                ),
              if (timers != null) TimerList(timers: timers),
              label('Ingredientes preparados'),
              for (var i = 0; i < ingredients.length; i++)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ingredients[i]),
                  value: checked.contains(i),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        checked.add(i);
                      } else {
                        checked.remove(i);
                      }
                    });
                    persist();
                  },
                ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

class TimerList extends StatelessWidget {
  const TimerList({super.key, required this.timers});
  final KitchenTimers timers;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: timers,
    builder: (c, _) => Column(
      children: [
        if (timers.warning.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(timers.warning),
          ),
        for (final t in timers.items)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t['name'],
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        timers.remaining(t) <= 0
                            ? '¡Terminado!'
                            : '${timers.remaining(t) ~/ 60}:${(timers.remaining(t) % 60).toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 24),
                      ),
                      IconButton(
                        tooltip: 'Eliminar temporizador',
                        onPressed: () => timers.remove(t),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => timers.toggle(t),
                        icon: Icon(
                          t['paused'] == true ? Icons.play_arrow : Icons.pause,
                        ),
                        label: Text(t['paused'] == true ? 'Seguir' : 'Pausar'),
                      ),
                      TextButton(
                        onPressed: () => timers.minute(t),
                        child: const Text('+1 min'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

Future<void> timerDialog(
  BuildContext context,
  KitchenTimers timers, {
  int initialMinutes = 10,
  String initialName = '',
}) async {
  final name = TextEditingController(
        text: initialName.isEmpty ? 'Cocina' : initialName,
      ),
      minutes = TextEditingController(text: '$initialMinutes');
  await showDialog(
    context: context,
    builder: (c) => ManagedDialogBuilder(
      controllers: [name, minutes],
      builder: (c, _) => AlertDialog(
        title: const Text('Nuevo temporizador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Minutos · 1 a 1440',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => guard(c, () async {
              final n = int.tryParse(minutes.text);
              if (n == null || n < 1 || n > 1440) {
                throw Exception('Introduce entre 1 y 1440 minutos.');
              }
              await timers.add(
                name.text.trim().isEmpty ? 'Cocina' : name.text.trim(),
                n * 60,
              );
              if (c.mounted) Navigator.pop(c);
            }),
            child: const Text('Iniciar'),
          ),
        ],
      ),
    ),
  );
}

const weekdays = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

