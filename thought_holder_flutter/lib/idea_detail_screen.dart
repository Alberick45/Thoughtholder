import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'thought_provider.dart';
import 'utils/effort.dart';
import 'utils/nlp_engine.dart';
import 'utils/title_generator.dart';
import 'widgets/effort_picker.dart';
import 'widgets/keyboard_safe_sheet.dart';

class IdeaDetailScreen extends StatefulWidget {
  final Map<String, dynamic> thought;

  const IdeaDetailScreen({super.key, required this.thought});

  @override
  State<IdeaDetailScreen> createState() => _IdeaDetailScreenState();
}

class _IdeaDetailScreenState extends State<IdeaDetailScreen> {
  late List<String> keywords;
  late List<Map<String, dynamic>> similarThoughts;

  @override
  void initState() {
    super.initState();
    final content = widget.thought['content'] ?? '';
    keywords = NLPEngine.extractKeywords(content, limit: 6);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = Provider.of<ThoughtProvider>(context, listen: false);
    similarThoughts = NLPEngine.findSimilarThoughts(widget.thought, provider.thoughts);
  }

  Future<void> _launchSearch(String query) async {
    final Uri url = Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(query)}');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not launch search for $query')));
      }
    }
  }

  void _showEditDialog(
    BuildContext context,
    ThoughtProvider provider,
    Map<String, dynamic> thought,
  ) {
    final thoughtId = thought['thought_id'] as String? ?? 'LOG';
    final controller = TextEditingController(text: thought['content'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => KeyboardSafeSheet(
        isDialog: true,
        maxWidth: 480,
        backgroundColor: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text('Edit $thoughtId',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
        ),
        pinnedFooter: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () async {
                  final newContent = controller.text.trim();
                  if (newContent.isNotEmpty) {
                    Navigator.pop(ctx);
                    final now = DateTime.now().millisecondsSinceEpoch;
                    await provider.updateContent(thought['id'], newContent,
                        editedAt: now);
                    setState(() {
                      keywords =
                          NLPEngine.extractKeywords(newContent, limit: 6);
                    });
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
        child: TextField(
          controller: controller,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Edit your idea...',
            hintStyle: TextStyle(color: Colors.white38),
            border: OutlineInputBorder(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ThoughtProvider>(context);
    final currentThought = provider.thoughts.firstWhere(
      (t) => t['id'] == widget.thought['id'],
      orElse: () => widget.thought,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          TitleGenerator.getIdeaName(currentThought),
          style: TextStyle(
            color: Theme.of(context).primaryColor,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white70),
            onPressed: () => _showEditDialog(context, provider, currentThought),
            tooltip: 'Edit idea',
          ),
        ],
      ),
      body: SelectionArea(child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroHeader(context, currentThought),
              const SizedBox(height: 20),
              _buildSortStateSection(context, provider, currentThought),
              const SizedBox(height: 20),
              EffortPicker(
                timeVal: currentThought['time_val'],
                energy: Effort.energyOf(currentThought['tags']),
                alignment: WrapAlignment.start,
                labelStyle: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                onTime: (t) => provider.setEffort(currentThought['id'].toString(), t),
                onEnergy: (e) => provider.setTags(
                    currentThought['id'].toString(), Effort.withEnergy(currentThought['tags'], e)),
              ),
              const SizedBox(height: 20),
              _buildProjectSection(context, provider, currentThought),
              const SizedBox(height: 20),
              _buildSubtasksSection(context, provider, currentThought),
              const SizedBox(height: 30),
              if (similarThoughts.isNotEmpty) ...[
                _buildSectionTitle('NEURAL GRAPH'),
                _buildMiniGraph(context),
                const SizedBox(height: 30),
              ],
              if (keywords.isNotEmpty) ...[
                _buildSectionTitle('EXTRACTED KEYWORDS'),
                _buildKeywordsSection(),
                const SizedBox(height: 30),
                _buildSectionTitle('WEB ENRICHMENT'),
                _buildWebResultsSection(),
                const SizedBox(height: 30),
              ],
              if (similarThoughts.isNotEmpty) ...[
                _buildSectionTitle('SIMILAR IDEAS'),
                _buildSimilarIdeasSection(),
                const SizedBox(height: 40),
              ],
            ],
          ),
        ),
      )),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  Widget _buildHeroHeader(BuildContext context, Map<String, dynamic> thought) {
    final editedVal =
        thought['edited_at'] ?? thought['editedAt'];
    DateTime? editedDate;
    if (editedVal is int) {
      editedDate = DateTime.fromMillisecondsSinceEpoch(editedVal);
    } else if (editedVal is String) {
      editedDate = DateTime.tryParse(editedVal);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).primaryColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
            blurRadius: 20,
            spreadRadius: -5,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            thought['content'] ?? '',
            style: const TextStyle(
              fontSize: 18,
              height: 1.6,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (editedDate != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.edit_outlined, size: 14, color: Colors.white54),
                const SizedBox(width: 6),
                Text(
                  'Edited ${_formatDate(editedDate)}',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  bool _isFiled(Map<String, dynamic> t) {
    final b = t['bucket'];
    return b != null && b.toString().trim().isNotEmpty;
  }

  List<Map<String, dynamic>> _subtasksOf(Map<String, dynamic> t) {
    final raw = t['subtasks_json'];
    if (raw is! String || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _pickBlockedBy(
    BuildContext context,
    ThoughtProvider provider,
    Map<String, dynamic> thought,
  ) async {
    final candidates = provider.thoughts
        .where((t) =>
            t['id'] != thought['id'] &&
            !provider.isDone(t) &&
            !provider.isTrashed(t) &&
            _isFiled(t))
        .toList();
    final selected = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Waiting on which item?'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, '__none__'),
            child: const Text('None (not blocked)'),
          ),
          for (final c in candidates.take(50))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, c['id']?.toString()),
              child: Text(
                TitleGenerator.getIdeaName(c),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
    if (selected == null) return;
    if (selected == '__none__') {
      await provider.setBlockedByProject(thought['id'].toString(), null);
    } else {
      await provider.setBlockedByProject(thought['id'].toString(), selected);
    }
  }

  Widget _buildSortStateSection(
    BuildContext context,
    ThoughtProvider provider,
    Map<String, dynamic> thought,
  ) {
    final filed = _isFiled(thought);
    final sortState = (thought['sort_state'] as String?) ?? (filed ? 'filed' : 'unsorted');
    final blockedBy = thought['blocked_by_project_id']?.toString();
    Map<String, dynamic>? blocker;
    if (blockedBy != null && blockedBy.isNotEmpty) {
      for (final t in provider.thoughts) {
        if (t['id']?.toString() == blockedBy) {
          blocker = t;
          break;
        }
      }
    }
    final statusLabel = !filed
        ? 'Unsorted'
        : (sortState == 'blocked' ? 'Blocked (waiting on?)' : 'Filed');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildSectionTitle('STATUS'),
        Text(statusLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        if (filed && sortState == 'blocked')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              blocker == null
                  ? 'Waiting on: (selected item not found)'
                  : 'Waiting on: ${TitleGenerator.getIdeaName(blocker)}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        if (filed) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(
              onPressed: () => _pickBlockedBy(context, provider, thought),
              child: Text(sortState == 'blocked' ? 'Change blocker' : 'Mark blocked'),
            ),
            if (sortState == 'blocked')
              TextButton(
                onPressed: () => provider.setBlockedByProject(thought['id'].toString(), null),
                child: const Text('Clear blocked'),
              ),
          ]),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('File this idea to set blocked status or subtasks.',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ),
      ]),
    );
  }

  Widget _buildProjectSection(
    BuildContext context,
    ThoughtProvider provider,
    Map<String, dynamic> thought,
  ) {
    final controller = TextEditingController(text: (thought['project_id'] as String?) ?? '');
    final current = (thought['project_id'] as String?)?.trim() ?? '';
    final whereVal = ((thought['where_val'] as String?) ?? 'unset').trim();
    const whereLabels = {'laptop': 'Laptop', 'anywhere': 'Anywhere', 'out': 'Out', 'unset': 'Not set'};
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildSectionTitle('PROJECT / WHERE'),
        Text(current.isEmpty ? 'No project' : current,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Project name (optional)',
                hintStyle: TextStyle(color: Colors.white38),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () async {
              await provider.setProjectId(thought['id'].toString(), controller.text);
              if (context.mounted) FocusScope.of(context).unfocus();
            },
            child: const Text('Save'),
          ),
        ]),
        if (current.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => provider.setProjectId(thought['id'].toString(), null),
              child: const Text('Clear project'),
            ),
          ),
        const SizedBox(height: 10),
        Text('Where', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final v in const ['laptop', 'anywhere', 'out'])
            ChoiceChip(
              label: Text(whereLabels[v]!),
              selected: whereVal == v,
              onSelected: (_) => provider.setWhereVal(thought['id'].toString(), v),
            ),
          if (whereVal != 'unset')
            TextButton(onPressed: () => provider.setWhereVal(thought['id'].toString(), 'unset'), child: const Text('Clear')),
        ]),
      ]),
    );
  }

  Widget _buildSubtasksSection(
    BuildContext context,
    ThoughtProvider provider,
    Map<String, dynamic> thought,
  ) {
    if (!_isFiled(thought)) return const SizedBox.shrink();
    final subtasks = _subtasksOf(thought);
    final controller = TextEditingController();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _buildSectionTitle('SUBTASKS'),
        for (int i = 0; i < subtasks.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: subtasks[i]['done'] == true,
            onChanged: (v) async {
              final next = subtasks.map((e) => Map<String, dynamic>.from(e)).toList();
              next[i]['done'] = v == true;
              await provider.updateSubtasks(thought['id'].toString(), next);
            },
            title: Text(
              (subtasks[i]['text'] ?? '').toString(),
              style: TextStyle(
                color: Colors.white,
                decoration: subtasks[i]['done'] == true ? TextDecoration.lineThrough : null,
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            secondary: IconButton(
              icon: const Icon(Icons.close, size: 18, color: Colors.white54),
              tooltip: 'Remove subtask',
              onPressed: () async {
                final next = subtasks.map((e) => Map<String, dynamic>.from(e)).toList()..removeAt(i);
                await provider.updateSubtasks(thought['id'].toString(), next);
              },
            ),
          ),
        Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Add a subtask...',
                hintStyle: TextStyle(color: Colors.white38),
                isDense: true,
              ),
              onSubmitted: (_) async {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                final next = subtasks.map((e) => Map<String, dynamic>.from(e)).toList();
                next.add({'id': DateTime.now().microsecondsSinceEpoch.toString(), 'text': text, 'done': false});
                await provider.updateSubtasks(thought['id'].toString(), next);
                controller.clear();
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white70),
            tooltip: 'Add subtask',
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              final next = subtasks.map((e) => Map<String, dynamic>.from(e)).toList();
              next.add({'id': DateTime.now().microsecondsSinceEpoch.toString(), 'text': text, 'done': false});
              await provider.updateSubtasks(thought['id'].toString(), next);
              controller.clear();
            },
          ),
        ]),
      ]),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 11,
          letterSpacing: 2.0,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildKeywordsSection() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: keywords.map((kw) {
        return ActionChip(
          label: Text('#$kw', style: const TextStyle(color: Colors.white)),
          backgroundColor: Theme.of(context).colorScheme.surface,
          side: const BorderSide(color: Colors.white10),
          onPressed: () => _launchSearch(kw),
        );
      }).toList(),
    );
  }

  Widget _buildWebResultsSection() {
    return Column(
      children: keywords.take(2).map((kw) {
        return Card(
          color: Theme.of(context).colorScheme.surface,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.white10),
          ),
          child: InkWell(
            onTap: () => _launchSearch(kw),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.travel_explore, color: Colors.blueAccent, size: 20),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Search: "$kw"', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        const Text('Tap to explore web results and articles related to this topic.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                  const Icon(Icons.open_in_new, color: Colors.white24, size: 16),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSimilarIdeasSection() {
    return Column(
      children: similarThoughts.map((item) {
        final t = item;
        final similarity = (t['similarity_score'] as double) * 100;
        return Card(
          color: Theme.of(context).colorScheme.surface,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.white10),
          ),
          child: InkWell(
            onTap: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => IdeaDetailScreen(thought: t)),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        t['thought_id'],
                        style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('${similarity.toStringAsFixed(0)}% Match', style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 10, fontWeight: FontWeight.bold)),
                      )
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t['content'] ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMiniGraph(BuildContext context) {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CustomPaint(
          painter: NeuralGraphPainter(
            context: context,
            centerNode: widget.thought,
            orbitNodes: similarThoughts,
          ),
        ),
      ),
    );
  }
}

class NeuralGraphPainter extends CustomPainter {
  final BuildContext context;
  final Map<String, dynamic> centerNode;
  final List<Map<String, dynamic>> orbitNodes;

  NeuralGraphPainter({required this.context, required this.centerNode, required this.orbitNodes});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final primaryColor = Theme.of(context).primaryColor;

    final linePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.2)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final nodePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.fill;

    // Draw lines and orbiting nodes
    final int nodeCount = orbitNodes.length;
    final double radius = math.min(size.width, size.height) * 0.35;

    for (int i = 0; i < nodeCount; i++) {
      final double angle = (i * 2 * math.pi) / nodeCount;
      final double similarity = orbitNodes[i]['similarity_score'] as double;
      // Distance inversely proportional to similarity (higher similarity -> closer)
      final double adjustedRadius = radius * (1.2 - similarity); 
      
      final double x = center.dx + adjustedRadius * math.cos(angle);
      final double y = center.dy + adjustedRadius * math.sin(angle);
      final Offset orbitCenter = Offset(x, y);

      // Draw connection line
      linePaint.color = primaryColor.withValues(alpha: 0.1 + (similarity * 0.5));
      linePaint.strokeWidth = 1.0 + (similarity * 2);
      canvas.drawLine(center, orbitCenter, linePaint);

      // Draw orbiting node
      nodePaint.color = Colors.white.withValues(alpha: 0.3 + (similarity * 0.7));
      canvas.drawCircle(orbitCenter, 4 + (similarity * 4), nodePaint);
    }

    // Draw center node (pulsing effect simulation)
    nodePaint.color = primaryColor.withValues(alpha: 0.2);
    canvas.drawCircle(center, 24, nodePaint);
    nodePaint.color = primaryColor.withValues(alpha: 0.4);
    canvas.drawCircle(center, 16, nodePaint);
    nodePaint.color = primaryColor;
    canvas.drawCircle(center, 8, nodePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
