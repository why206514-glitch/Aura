import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/ingredient.dart';
import '../services/database_service.dart';
import '../services/ingredient_service.dart';

/// 食材管理页面
class IngredientScreen extends StatefulWidget {
  const IngredientScreen({super.key});

  @override
  State<IngredientScreen> createState() => _IngredientScreenState();
}

class _IngredientScreenState extends State<IngredientScreen> {
  List<Ingredient> _ingredients = [];
  List<RecipeSuggestion> _recipes = [];
  bool _loading = true;
  bool _recipeLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _ingredients = await DatabaseService.getIngredients();
    setState(() => _loading = false);
  }

  Future<void> _suggest() async {
    if (_ingredients.isEmpty) return;
    setState(() => _recipeLoading = true);
    _recipes = await IngredientService.suggestRecipes(_ingredients);
    setState(() => _recipeLoading = false);
  }

  void _addIngredient() {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    var unit = '个';
    var category = '蔬菜';
    var hasExpiry = false;
    var expiryDate = DateTime.now().add(const Duration(days: 7));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('添加食材',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                        labelText: '食材名称', hintText: '例如：土豆、鸡蛋'),
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: qtyCtrl,
                          decoration: const InputDecoration(labelText: '数量'),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: '单位'),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: unit,
                              isDense: true,
                              isExpanded: true,
                              items: '克/个/毫升/把/根/包/袋/颗/盒/瓶/斤'
                                  .split('/')
                                  .map((u) => DropdownMenuItem(
                                      value: u, child: Text(u)))
                                  .toList(),
                              onChanged: (v) => setModalState(() => unit = v!),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(labelText: '分类'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: category,
                        isDense: true,
                        isExpanded: true,
                        items: '蔬菜/肉类/主食/调味品/乳制品/水果/豆制品/其他'
                            .split('/')
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) => setModalState(() => category = v!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Checkbox(
                          value: hasExpiry,
                          onChanged: (v) => setModalState(() => hasExpiry = v!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text('设置过期时间', style: TextStyle(fontSize: 13)),
                      if (hasExpiry) ...[
                        const Spacer(),
                        TextButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(
                            '${expiryDate.month}/${expiryDate.day}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: expiryDate,
                              firstDate: DateTime.now(),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setModalState(() => expiryDate = picked);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (nameCtrl.text.isEmpty) return;
                        final qty = double.tryParse(qtyCtrl.text) ?? 1;
                        final item = Ingredient(
                          id: const Uuid().v4(),
                          name: nameCtrl.text,
                          quantity: qty,
                          unit: unit,
                          category: category,
                          expiresAt: hasExpiry ? expiryDate : null,
                        );
                        DatabaseService.saveIngredient(item).then((_) {
                          _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                        });
                      },
                      child: const Text('添加'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Color _categoryColor(String cat) {
    switch (cat) {
      case '蔬菜':
        return const Color(0xFF4A7C59);
      case '肉类':
        return const Color(0xFFC0392B);
      case '主食':
        return const Color(0xFFE8A838);
      case '水果':
        return const Color(0xFFE67E22);
      case '乳制品':
        return const Color(0xFF3498DB);
      case '调味品':
        return const Color(0xFF8E44AD);
      default:
        return const Color(0xFF6B6B6B);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5),
      appBar: AppBar(
        title: const Text('我的食材'),
        actions: [
          IconButton(
            icon: const Icon(Icons.restaurant, size: 22),
            tooltip: '推荐食谱',
            onPressed: _ingredients.isNotEmpty ? _suggest : null,
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 24),
            onPressed: _addIngredient,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _ingredients.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.kitchen,
                          size: 64, color: const Color(0xFFB0B0B0)),
                      const SizedBox(height: 16),
                      const Text('还没有添加食材',
                          style: TextStyle(
                              fontSize: 16, color: Color(0xFFB0B0B0))),
                      const SizedBox(height: 8),
                      const Text('点击右上角 + 添加家中食材',
                          style: TextStyle(
                              fontSize: 13, color: Color(0xFFB0B0B0))),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _ingredients.length,
                        itemBuilder: (_, i) {
                          final item = _ingredients[i];
                          final isExpiring = item.expiresAt != null &&
                              item.expiresAt!
                                      .difference(DateTime.now())
                                      .inDays <=
                                  2;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: _categoryColor(item.category)
                                    .withValues(alpha: 0.15),
                                child: Icon(
                                  Icons.fastfood,
                                  color: _categoryColor(item.category),
                                  size: 20,
                                ),
                              ),
                              title: Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500)),
                              subtitle: Text(
                                '${item.quantity}${item.unit} · ${item.category}${item.expiresAt != null ? ' · ${item.expiresAt!.difference(DateTime.now()).inDays}天后过期' : ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isExpiring
                                      ? const Color(0xFFC0392B)
                                      : const Color(0xFFB0B0B0),
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 18, color: Color(0xFFB0B0B0)),
                                onPressed: () {
                                  DatabaseService.deleteIngredient(item.id)
                                      .then((_) => _load());
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    // 推荐食谱
                    if (_recipes.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        color: const Color(0xFF4A7C59).withValues(alpha: 0.05),
                        child: Row(
                          children: [
                            const Icon(Icons.lightbulb,
                                color: Color(0xFF4A7C59), size: 18),
                            const SizedBox(width: 8),
                            const Text('推荐食谱',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF4A7C59))),
                            const Spacer(),
                            if (!_recipeLoading)
                              TextButton(
                                onPressed: _suggest,
                                child: const Text('换一批',
                                    style: TextStyle(fontSize: 12)),
                              ),
                          ],
                        ),
                      ),
                      if (_recipeLoading)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: _recipes.length,
                          itemBuilder: (_, i) {
                            final r = _recipes[i];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ExpansionTile(
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(r.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: r.difficulty == '简单'
                                            ? const Color(0xFF4A7C59)
                                                .withValues(alpha: 0.1)
                                            : const Color(0xFFE8A838)
                                                .withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(r.difficulty,
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: r.difficulty == '简单'
                                                  ? const Color(0xFF4A7C59)
                                                  : const Color(0xFFE8A838))),
                                    ),
                                    const SizedBox(width: 8),
                                    Text('${r.cookMinutes}分钟',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFFB0B0B0))),
                                  ],
                                ),
                                subtitle: Text(
                                  '用到的食材：${r.usedIngredients.join('、')}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (int j = 0; j < r.steps.length; j++)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 4),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text('${j + 1}. ',
                                                    style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color:
                                                            Color(0xFF4A7C59))),
                                                Expanded(
                                                    child: Text(r.steps[j],
                                                        style: const TextStyle(
                                                            fontSize: 13))),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ],
                ),
    );
  }
}
