import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/app_scope.dart';
import '../../../core/localization/l10n.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/hms_button.dart';
import '../../../shared/widgets/hms_card.dart';
import '../../../shared/widgets/hms_dialog.dart';
import '../../../shared/widgets/hms_search_field.dart';
import '../../../shared/widgets/hms_text_field.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../../shared/widgets/states.dart';
import '../../../shared/widgets/tone.dart';
import '../../patient/record_loader.dart';
import '../../patient/ui/patient_ui.dart';
import '../../pharmacy/data/pharmacy_models.dart';
import '../../reception/ui/appointment_form.dart' show bookingErrorMessage;
import '../data/inventory_repository.dart';
import 'inventory_movements.dart';
import 'inventory_purchases.dart';
import 'inventory_requisitions.dart';
import 'inventory_suppliers.dart';

/// The server's Medicine.reorder_level default (web DEFAULT_REORDER_LEVEL).
const _defaultReorderLevel = 10;

enum _StockFilter { all, low, out }

enum _Tab { stock, suppliers, purchases, requisitions, movements }

int _reorderOf(Medicine m) => m.reorderLevel ?? _defaultReorderLevel;

/// Web `stockStatus`.
_StockFilter _statusOf(Medicine m) => m.quantity == 0
    ? _StockFilter.out
    : m.quantity <= _reorderOf(m)
    ? _StockFilter.low
    : _StockFilter.all;

/// `/inventory` (web Inventory.jsx): stock levels and suppliers. The store
/// roles change stock and suppliers; others read them. Purchase orders,
/// requisitions and issues follow in later parity work.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final _services = AppScope.read(context);
  late final RecordLoader<List<Medicine>> _items = RecordLoader(
    _services.pharmacy.medicines,
  );
  late final RecordLoader<List<Supplier>> _suppliers = RecordLoader(
    () =>
        _services.inventory.suppliers(_services.session.activeHospitalId ?? 0),
  );
  late final RecordLoader<List<PurchaseOrder>> _purchases = RecordLoader(
    () =>
        _services.inventory.purchases(_services.session.activeHospitalId ?? 0),
  );
  late final RecordLoader<List<Requisition>> _requisitions = RecordLoader(
    () => _services.inventory.requisitions(
      _services.session.activeHospitalId ?? 0,
    ),
  );
  late final bool _canEdit = storeRoles.contains(
    _services.session.state.activeRole,
  );
  _Tab _tab = _Tab.stock;
  _StockFilter _filter = _StockFilter.all;
  String _search = '';
  String? _notice;

  @override
  void initState() {
    super.initState();
    _items.load();
    _suppliers.load();
    _purchases.load();
    _requisitions.load();
  }

  @override
  void dispose() {
    _items.dispose();
    _suppliers.dispose();
    _purchases.dispose();
    _requisitions.dispose();
    super.dispose();
  }

  Future<void> _adjust(Medicine item) async {
    final t = context.l10n;
    setState(() => _notice = null);
    final done = await _showAdjustForm(context, item);
    if (done != true || !mounted) return;
    setState(() => _notice = t.invUpdated(item.name));
    await _items.load();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final hospital = _services.session.state.activeHospital?.name ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(title: t.navInventory, description: t.invIntro(hospital)),
        const SizedBox(height: AppSpacing.x4),
        ListenableBuilder(
          listenable: Listenable.merge([_suppliers, _purchases, _requisitions]),
          builder: (context, _) => Wrap(
            spacing: AppSpacing.x2,
            runSpacing: AppSpacing.x2,
            children: [
              ChoiceChip(
                label: Text(t.invTabStock),
                selected: _tab == _Tab.stock,
                onSelected: (_) => setState(() => _tab = _Tab.stock),
              ),
              ChoiceChip(
                label: Text(
                  t.invTabSuppliers('${_suppliers.data?.length ?? 0}'),
                ),
                selected: _tab == _Tab.suppliers,
                onSelected: (_) => setState(() => _tab = _Tab.suppliers),
              ),
              ChoiceChip(
                label: Text(t.poTab('${_purchases.data?.length ?? 0}')),
                selected: _tab == _Tab.purchases,
                onSelected: (_) => setState(() => _tab = _Tab.purchases),
              ),
              ChoiceChip(
                label: Text(t.reqTab),
                selected: _tab == _Tab.requisitions,
                onSelected: (_) => setState(() => _tab = _Tab.requisitions),
              ),
              ChoiceChip(
                label: Text(t.mvTab),
                selected: _tab == _Tab.movements,
                onSelected: (_) => setState(() => _tab = _Tab.movements),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.x4),
        if (_notice != null) ...[
          HmsAlert(tone: AlertTone.success, title: _notice!),
          const SizedBox(height: AppSpacing.x4),
        ],
        switch (_tab) {
          _Tab.stock => RecordSection<List<Medicine>>(
            loader: _items,
            builder: (context, items) => _stock(t, items),
          ),
          _Tab.suppliers => SuppliersPanel(
            loader: _suppliers,
            canEdit: _canEdit,
          ),
          _Tab.purchases => ListenableBuilder(
            listenable: Listenable.merge([_suppliers, _items]),
            builder: (context, _) => PurchasesPanel(
              loader: _purchases,
              suppliers: _suppliers.data ?? const [],
              medicines: _items.data ?? const [],
              canEdit: _canEdit,
              canCancel: approverRoles.contains(
                _services.session.state.activeRole,
              ),
              onStockChanged: _items.load,
            ),
          ),
          _Tab.requisitions => ListenableBuilder(
            listenable: Listenable.merge([_suppliers, _items]),
            builder: (context, _) => RequisitionsPanel(
              loader: _requisitions,
              medicines: _items.data ?? const [],
              suppliers: _suppliers.data ?? const [],
              canRaise: requesterRoles.contains(
                _services.session.state.activeRole,
              ),
              canApprove: approverRoles.contains(
                _services.session.state.activeRole,
              ),
              canOrder: _canEdit,
              onOrdered: _purchases.load,
            ),
          ),
          _Tab.movements => ListenableBuilder(
            listenable: _items,
            builder: (context, _) => MovementsPanel(
              medicines: _items.data ?? const [],
              canEdit: _canEdit,
              onStockChanged: _items.load,
            ),
          ),
        },
      ],
    );
  }

  Widget _stock(AppLocalizations t, List<Medicine> items) {
    final low = items.where((m) => _statusOf(m) == _StockFilter.low).length;
    final out = items.where((m) => _statusOf(m) == _StockFilter.out).length;
    final units = items.fold<int>(0, (sum, m) => sum + m.quantity);
    final q = _search.trim().toLowerCase();
    final shown = [
      for (final m in items)
        if ((_filter == _StockFilter.all || _statusOf(m) == _filter) &&
            (q.isEmpty ||
                [
                  m.name,
                  m.category ?? '',
                  m.supplierName ?? '',
                ].any((v) => v.toLowerCase().contains(q))))
          m,
    ];
    Widget tile(String key, _StockFilter? filter, StatTile child) =>
        GestureDetector(
          key: ValueKey(key),
          onTap: filter == null ? null : () => setState(() => _filter = filter),
          child: child,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatTileGrid(
          children: [
            tile(
              'inv-tile-items',
              _StockFilter.all,
              StatTile(
                label: t.invItems,
                value: '${items.length}',
                icon: LucideIcons.package,
              ),
            ),
            tile(
              'inv-tile-units',
              null,
              StatTile(
                label: t.invUnits,
                value: '$units',
                icon: LucideIcons.boxes,
                tone: HmsTone.success,
              ),
            ),
            tile(
              'inv-tile-low',
              _StockFilter.low,
              StatTile(
                label: t.invLow,
                value: '$low',
                icon: LucideIcons.packageMinus,
                tone: HmsTone.warning,
              ),
            ),
            tile(
              'inv-tile-out',
              _StockFilter.out,
              StatTile(
                label: t.invOut,
                value: '$out',
                icon: LucideIcons.packageX,
                tone: HmsTone.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.x4),
        HmsSearchField(
          key: const ValueKey('inv-search'),
          hint: t.invSearch,
          onChanged: (text) => setState(() => _search = text),
        ),
        const SizedBox(height: AppSpacing.x3),
        HmsCard(
          child: shown.isEmpty
              ? HmsEmptyState(compact: true, title: t.invNone)
              : HmsDividedColumn(children: [for (final m in shown) _row(t, m)]),
        ),
      ],
    );
  }

  Widget _row(AppLocalizations t, Medicine m) {
    final status = _statusOf(m);
    return Padding(
      padding: AppSpacing.cardRow,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.name,
                  style: AppTypography.body(weight: FontWeight.w600),
                ),
                Text(
                  [
                    t.invItemLine(
                      '${m.quantity}',
                      m.unit ?? '',
                      '${_reorderOf(m)}',
                    ),
                    ?m.category,
                    ?m.supplierName,
                  ].join(' · '),
                  style: AppTypography.small(),
                ),
                const SizedBox(height: AppSpacing.x1),
                StatusBadge(
                  status: switch (status) {
                    _StockFilter.out => 'Out of Stock',
                    _StockFilter.low => 'Low Stock',
                    _StockFilter.all => 'Active',
                  },
                  label: switch (status) {
                    _StockFilter.out => t.invOutOfStock,
                    _StockFilter.low => t.invLowStock,
                    _StockFilter.all => t.invInStock,
                  },
                ),
              ],
            ),
          ),
          if (_canEdit)
            IconButton(
              key: ValueKey('stock-adjust-${m.id}'),
              tooltip: t.invUpdateStock,
              icon: const Icon(LucideIcons.arrowUpDown, size: 18),
              onPressed: () => _adjust(m),
            ),
        ],
      ),
    );
  }
}

Future<bool?> _showAdjustForm(BuildContext context, Medicine item) {
  final t = context.l10n;
  final form = GlobalKey<_AdjustFormState>();
  final saving = ValueNotifier(false);
  return showHmsModal<bool>(
    context,
    title: t.invUpdateStock,
    description: [
      item.name,
      '${item.quantity} ${item.unit ?? ''}'.trim(),
    ].join(' · '),
    body: _AdjustForm(key: form, item: item, saving: saving),
    actions: (dialogContext) => [
      HmsButton(
        label: t.cancel,
        variant: HmsButtonVariant.secondary,
        surface: HmsSurface.card,
        onPressed: () => Navigator.of(dialogContext).pop(),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: saving,
        builder: (_, busy, _) => HmsButton(
          key: const ValueKey('adjust-save'),
          label: t.invUpdateStock,
          surface: HmsSurface.card,
          onPressed: busy ? null : () => form.currentState?.submit(),
        ),
      ),
    ],
  ).whenComplete(saving.dispose);
}

class _AdjustForm extends StatefulWidget {
  const _AdjustForm({super.key, required this.item, required this.saving});

  final Medicine item;
  final ValueNotifier<bool> saving;

  @override
  State<_AdjustForm> createState() => _AdjustFormState();
}

class _AdjustFormState extends State<_AdjustForm> {
  final _qty = TextEditingController();
  final _reason = TextEditingController();
  bool _add = true;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final t = context.l10n;
    final item = widget.item;
    final quantity = int.tryParse(_qty.text.trim()) ?? 0;
    final problem = quantity <= 0
        ? t.invQtyPositive
        : !_add && quantity > item.quantity
        ? t.invOnlyAvailable('${item.quantity}', item.unit ?? '')
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);
    widget.saving.value = true;
    try {
      await AppScope.read(context).inventory.adjustStock(
        medicineId: item.id,
        add: _add,
        quantity: quantity,
        reason: _reason.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = bookingErrorMessage(t, error));
    } finally {
      if (mounted) widget.saving.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          HmsAlert(tone: AlertTone.danger, title: _error!),
          const SizedBox(height: AppSpacing.x3),
        ],
        DropdownButtonFormField<bool>(
          key: const ValueKey('adjust-type'),
          initialValue: _add,
          isExpanded: true,
          items: [
            DropdownMenuItem(value: true, child: Text(t.invAddStock)),
            DropdownMenuItem(value: false, child: Text(t.invRemoveStock)),
          ],
          onChanged: (v) => setState(() => _add = v ?? _add),
        ),
        const SizedBox(height: AppSpacing.x3),
        HmsTextField(
          key: const ValueKey('adjust-qty'),
          label: t.invQuantity,
          controller: _qty,
          required: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: AppSpacing.x3),
        HmsTextField(
          key: const ValueKey('adjust-reason'),
          label: t.invReason,
          controller: _reason,
          placeholder: t.invReasonHint,
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }
}
