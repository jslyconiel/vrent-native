import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';

import '../../models/app_user.dart';
import '../../models/audit_log.dart';

import '../../repositories/admin_repository.dart';
import '../../services/audit_export_service.dart';

import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_stat_card.dart';
import '../../shared/widgets/premium_loading.dart';
import '../../shared/widgets/premium_empty_state.dart';

class AdminAuditLogsScreen extends StatefulWidget {
  final AppUser user;

  const AdminAuditLogsScreen({super.key, required this.user});

  @override
  State<AdminAuditLogsScreen> createState() => _AdminAuditLogsScreenState();
}

class _AdminAuditLogsScreenState extends State<AdminAuditLogsScreen> {
  final _repository = AdminRepository();

  final _searchController = TextEditingController();

  late Stream<List<AuditLog>> _stream;

  String _search = '';
  String _category = 'All actions';
  String _dateFilter = 'All dates';

  bool _exporting = false;

  static const _categories = [
    'All actions',
    'Users',
    'Verification',
    'Properties',
    'Roles',
    'Other',
  ];

  static const _dateFilters = [
    'All dates',
    'Today',
    'Last 7 days',
    'Last 30 days',
  ];

  bool get _authorized =>
      RBAC.hasPermission(widget.user, Permission.viewAuditLogs);

  @override
  void initState() {
    super.initState();
    _stream = _repository.watchAuditLogs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _reload() {
    setState(() {
      _stream = _repository.watchAuditLogs();
    });
  }

  void _clearFilters() {
    _searchController.clear();

    setState(() {
      _search = '';
      _category = 'All actions';
      _dateFilter = 'All dates';
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Timestamp unavailable';
    }

    return DateFormat('MMM d, yyyy • h:mm a').format(date.toLocal());
  }

  bool _matchesDate(DateTime? date) {
    if (_dateFilter == 'All dates') {
      return true;
    }

    if (date == null) {
      return false;
    }

    final now = DateTime.now();
    final localDate = date.toLocal();

    final today = DateTime(now.year, now.month, now.day);

    switch (_dateFilter) {
      case 'Today':
        return !localDate.isBefore(today) &&
            localDate.isBefore(today.add(const Duration(days: 1)));

      case 'Last 7 days':
        return !localDate.isBefore(now.subtract(const Duration(days: 7))) &&
            !localDate.isAfter(now);

      case 'Last 30 days':
        return !localDate.isBefore(now.subtract(const Duration(days: 30))) &&
            !localDate.isAfter(now);

      default:
        return true;
    }
  }

  List<AuditLog> _filterLogs(List<AuditLog> logs) {
    final query = _search.trim().toLowerCase();

    return logs.where((log) {
      final searchable = [
        log.id,
        log.actorId,
        log.actorName,
        log.actorRole,
        log.actorRoleLabel,
        log.action,
        log.actionLabel,
        log.description,
        log.targetId,
        log.targetType,
        log.category,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchable.contains(query);

      final matchesCategory =
          _category == 'All actions' || log.category == _category;

      return matchesSearch && matchesCategory && _matchesDate(log.createdAt);
    }).toList();
  }

  Color _actionColor(AuditLog log) {
    if (log.isNegativeAction) {
      return AppColors.error;
    }

    switch (log.category) {
      case 'Verification':
        return AppColors.success;

      case 'Users':
        return AppColors.success;

      case 'Properties':
        return AppColors.gold;

      case 'Roles':
        return AppColors.champagne;

      default:
        return AppColors.sage;
    }
  }

  IconData _actionIcon(AuditLog log) {
    switch (log.action) {
      case 'USER_SUSPENDED':
        return Icons.person_off_outlined;

      case 'USER_REACTIVATED':
        return Icons.person_outline;

      case 'OWNER_VERIFIED':
        return Icons.verified_user_outlined;

      case 'OWNER_VERIFICATION_REVOKED':
        return Icons.gpp_bad_outlined;

      case 'PROPERTY_RESTRICTED':
        return Icons.lock_outline;

      case 'PROPERTY_RESTRICTION_LIFTED':
        return Icons.lock_open;

      case 'ROLE_ASSIGNED':
      case 'ROLE_CHANGED':
        return Icons.security;

      default:
        return Icons.history;
    }
  }

  Future<void> _export(List<AuditLog> logs) async {
    if (!_authorized || _exporting || logs.isEmpty) {
      return;
    }

    setState(() => _exporting = true);

    try {
      await AuditExportService.export(logs);

      _message('Audit report exported.');
    } catch (_) {
      _message('Unable to export audit records.');
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return const Center(child: Text('Audit log access denied.'));
    }

    return StreamBuilder<List<AuditLog>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return PremiumEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load audit logs.',
            description:
                'Check your administrative permissions '
                'and connection.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }

        if (!snapshot.hasData) {
          return const PremiumLoading(
            message: 'Loading administrative activity...',
          );
        }

        final logs = snapshot.data!;
        final filtered = _filterLogs(logs);

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 850;

            return SingleChildScrollView(
              padding: EdgeInsets.all(wide ? 32 : 18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1450),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(filtered),

                      const SizedBox(height: 28),

                      _statistics(logs),

                      const SizedBox(height: 24),

                      _securityNotice(),

                      const SizedBox(height: 24),

                      _searchBar(),

                      const SizedBox(height: 16),

                      _filters(),

                      const SizedBox(height: 28),

                      Text(
                        'Recent activity',
                        style: AppTheme.editorial(fontSize: 30),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        '${filtered.length} of '
                        '${logs.length} loaded records',
                        style: const TextStyle(color: AppColors.sage),
                      ),

                      const SizedBox(height: 20),

                      if (logs.isEmpty)
                        const PremiumEmptyState(
                          icon: Icons.history,
                          title: 'No administrative activity.',
                          description:
                              'Administrative actions will '
                              'appear here when recorded.',
                        )
                      else if (filtered.isEmpty)
                        PremiumEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No matching records.',
                          description:
                              'Try changing your search '
                              'or selected filters.',
                          actionLabel: 'Clear filters',
                          onAction: _clearFilters,
                        )
                      else
                        ...filtered.map(
                          (log) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: _logCard(log),
                          ),
                        ),

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _header(List<AuditLog> filtered) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ADMINISTRATIVE INTELLIGENCE', style: AppTheme.eyebrow()),

        const SizedBox(height: 12),

        Text('Audit logs.', style: AppTheme.editorial(fontSize: 44)),

        const SizedBox(height: 12),

        const Text(
          'Transparency. Security. Accountability.',
          style: TextStyle(color: AppColors.sage, height: 1.6),
        ),

        const SizedBox(height: 22),

        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            PremiumButton(
              label: 'Export CSV',
              icon: Icons.download_outlined,
              loading: _exporting,
              onPressed: filtered.isEmpty || _exporting
                  ? null
                  : () => _export(filtered),
            ),

            PremiumButton(
              label: 'Refresh',
              icon: Icons.refresh,
              outlined: true,
              onPressed: _reload,
            ),
          ],
        ),
      ],
    );
  }

  Widget _statistics(List<AuditLog> logs) {
    final users = logs.where((log) => log.category == 'Users').length;

    final verification = logs
        .where((log) => log.category == 'Verification')
        .length;

    final properties = logs.where((log) => log.category == 'Properties').length;

    final roles = logs.where((log) => log.category == 'Roles').length;

    final cards = [
      PremiumStatCard(
        title: 'Loaded activities',
        value: '${logs.length}',
        icon: Icons.history,
      ),

      PremiumStatCard(
        title: 'User actions',
        value: '$users',
        icon: Icons.people_outline,
        accent: AppColors.champagne,
      ),

      PremiumStatCard(
        title: 'Verifications',
        value: '$verification',
        icon: Icons.verified_user_outlined,
        accent: AppColors.success,
      ),

      PremiumStatCard(
        title: 'Property actions',
        value: '$properties',
        icon: Icons.apartment_outlined,
        accent: AppColors.warning,
      ),

      PremiumStatCard(
        title: 'Role changes',
        value: '$roles',
        icon: Icons.security,
        accent: AppColors.gold,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1100
            ? 5
            : constraints.maxWidth >= 750
            ? 3
            : constraints.maxWidth >= 450
            ? 2
            : 1;

        const spacing = 14.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards.map((card) {
            return SizedBox(width: width, child: card);
          }).toList(),
        );
      },
    );
  }

  Widget _securityNotice() {
    return GlassPanel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.gold, size: 30),

          const SizedBox(width: 14),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Read-only administrative history',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.champagne,
                  ),
                ),

                SizedBox(height: 8),

                Text(
                  'This workspace displays the latest '
                  '100 recorded administrative activities. '
                  'Records cannot be edited or deleted '
                  'from this interface.',
                  style: TextStyle(color: AppColors.sage, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _search = value);
      },
      decoration: InputDecoration(
        hintText: 'Search administrative activity...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();

                  setState(() => _search = '');
                },
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }

  Widget _filters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _categories.map((category) {
            final selected = _category == category;

            return ChoiceChip(
              label: Text(category),
              selected: selected,
              selectedColor: AppColors.gold,
              labelStyle: TextStyle(
                color: selected ? AppColors.background : AppColors.ivory,
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) {
                setState(() => _category = category);
              },
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        DropdownButtonFormField<String>(
          key: ValueKey(_dateFilter),
          initialValue: _dateFilter,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Date range',
            prefixIcon: Icon(Icons.calendar_today),
          ),
          items: _dateFilters.map((filter) {
            return DropdownMenuItem(value: filter, child: Text(filter));
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _dateFilter = value);
            }
          },
        ),

        const SizedBox(height: 12),

        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _clearFilters,
            icon: const Icon(Icons.filter_alt_off),
            label: const Text('Clear filters'),
          ),
        ),
      ],
    );
  }

  Widget _logCard(AuditLog log) {
    final color = _actionColor(log);

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetails(log),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(_actionIcon(log), color: color, size: 26),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log.actionLabel,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      log.description.isEmpty
                          ? 'No description recorded.'
                          : log.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(height: 1.5),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      log.actorName.isEmpty
                          ? 'Unknown administrator'
                          : log.actorName,
                      style: const TextStyle(
                        color: AppColors.champagne,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _formatDate(log.createdAt),
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 12,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _chip(log.category, color),

                        if (log.actorRoleLabel.isNotEmpty)
                          _chip(log.actorRoleLabel, AppColors.sage),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              const Icon(Icons.chevron_right, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  void _showDetails(AuditLog log) {
    final color = _actionColor(log);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),

          icon: Icon(_actionIcon(log), color: color, size: 42),

          title: Text(
            log.actionLabel,
            textAlign: TextAlign.center,
            style: AppTheme.editorial(fontSize: 26),
          ),

          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _detail('Audit ID', log.id),

                  _detail('Administrator', log.actorName),

                  _detail('Administrator ID', log.actorId),

                  _detail('Administrator role', log.actorRoleLabel),

                  _detail('Action code', log.action),

                  _detail('Category', log.category),

                  _detail('Target ID', log.targetId),

                  _detail('Target type', log.targetType),

                  _detail('Date and time', _formatDate(log.createdAt)),

                  const SizedBox(height: 14),

                  _statusTransition(log),

                  const SizedBox(height: 20),

                  const Text(
                    'Administrative description',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  SelectableText(
                    log.description.isEmpty
                        ? 'No description recorded.'
                        : log.description,
                    style: const TextStyle(height: 1.6),
                  ),
                ],
              ),
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.sage, fontSize: 11),
          ),

          const SizedBox(height: 5),

          SelectableText(
            value.isEmpty ? 'Not recorded' : value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.ivory,
            ),
          ),

          const SizedBox(height: 8),

          const Divider(),
        ],
      ),
    );
  }

  Widget _statusTransition(AuditLog log) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Status transition',
            style: TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            'Previous: ${log.previousStatusLabel}',
            style: const TextStyle(color: AppColors.sage),
          ),

          const SizedBox(height: 10),

          const Icon(Icons.arrow_downward, color: AppColors.gold),

          const SizedBox(height: 10),

          Text(
            'New: ${log.newStatusLabel}',
            style: TextStyle(
              color: _actionColor(log),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
