import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/admin_service.dart';

/// Admin Reports Screen - Enhanced with Interactive Pie Charts
///
/// Features:
///   – Summary stat cards with KPIs
///   – Interactive Order Status Pie Chart
///   – Interactive District Revenue Pie Chart  
///   – Monthly Trend Overview
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _blue = Color(0xFF2563EB);
  static const _green = Color(0xFF16A34A);
  static const _orange = Color(0xFFF97316);
  static const _purple = Color(0xFFA855F7);
  static const _red = Color(0xFFEF4444);
  static const _cyan = Color(0xFF06B6D4);
  static const _indigo = Color(0xFF6366F1);

  final _service = AdminService();
  late Future<ReportData> _reportFuture;
  int _touchedIndexStatus = -1;
  int _touchedIndexDistrict = -1;

  @override
  void initState() {
    super.initState();
    _reportFuture = _service.getReportData();
  }

  void _refresh() => setState(() => _reportFuture = _service.getReportData());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: FutureBuilder<ReportData>(
                future: _reportFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data ?? const ReportData();
                  return RefreshIndicator(
                    onRefresh: () async => _refresh(),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSummaryCards(data),
                          const SizedBox(height: 16),
                          _buildOrderStatusPieChart(data),
                          const SizedBox(height: 16),
                          _buildDistrictRevenuePieChart(data),
                          const SizedBox(height: 16),
                          _buildMonthlyTrend(data),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        onPressed: _refresh,
        child: const Icon(Icons.refresh),
      ),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_blue, _blue.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Row(
              children: [
                Icon(Icons.arrow_back, color: Colors.white, size: 22),
                SizedBox(width: 10),
                Text(
                  'Analytics & Reports',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Last 6 months',
              style: TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Summary Cards ────────────────────────────────────────────────────────

  Widget _buildSummaryCards(ReportData data) {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            icon: Icons.shopping_bag_outlined,
            iconBg: _blue,
            label: 'Total Orders',
            value: '${data.totalOrders}',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryCard(
            icon: Icons.currency_rupee,
            iconBg: _green,
            label: 'Revenue',
            value: _fmtRevenue(data.totalRevenue),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required Color iconBg,
    required String label,
    required String value,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconBg, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: iconBg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }

  // ─── Order Status Pie Chart ───────────────────────────────────────────────

  Widget _buildOrderStatusPieChart(ReportData data) {
    final total = data.totalOrders == 0 ? 1 : data.totalOrders;
    final inProgress = (data.totalOrders - data.deliveredOrders - data.pendingOrders).clamp(0, total);
    final cancelled = (total - data.deliveredOrders - inProgress - data.pendingOrders).clamp(0, total);

    final sections = [
      _PieData('Delivered', data.deliveredOrders, _green),
      _PieData('In Progress', inProgress, _blue),
      _PieData('Pending', data.pendingOrders, _orange),
      if (cancelled > 0) _PieData('Cancelled', cancelled, _red),
    ];

    return _card(
      title: 'Order Status Distribution',
      icon: Icons.pie_chart,
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                pieTouchResponse == null ||
                                pieTouchResponse.touchedSection == null) {
                              _touchedIndexStatus = -1;
                              return;
                            }
                            _touchedIndexStatus =
                                pieTouchResponse.touchedSection!.touchedSectionIndex;
                          });
                        },
                      ),
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: List.generate(sections.length, (i) {
                        final isTouched = i == _touchedIndexStatus;
                        final radius = isTouched ? 65.0 : 55.0;
                        final data = sections[i];
                        final pct = (data.value / total * 100);

                        return PieChartSectionData(
                          color: data.color,
                          value: data.value.toDouble(),
                          title: pct > 5 ? '${pct.toStringAsFixed(0)}%' : '',
                          radius: radius,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sections.map((s) {
                      final pct = (s.value / total * 100);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: s.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.label,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    '${s.value} (${pct.toStringAsFixed(1)}%)',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── District Revenue Pie Chart ───────────────────────────────────────────

  Widget _buildDistrictRevenuePieChart(ReportData data) {
    final districts = data.districtStats.take(6).toList();
    if (districts.isEmpty) return const SizedBox.shrink();

    final colors = [_blue, _green, _purple, _orange, _cyan, _indigo];
    final totalRevenue = districts.fold<double>(
        0, (sum, d) => sum + d.totalRevenue);

    return _card(
      title: 'Revenue by District',
      icon: Icons.location_city,
      child: Column(
        children: [
          SizedBox(
            height: 240,
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (FlTouchEvent event, pieTouchResponse) {
                          setState(() {
                            if (!event.isInterestedForInteractions ||
                                pieTouchResponse == null ||
                                pieTouchResponse.touchedSection == null) {
                              _touchedIndexDistrict = -1;
                              return;
                            }
                            _touchedIndexDistrict =
                                pieTouchResponse.touchedSection!.touchedSectionIndex;
                          });
                        },
                      ),
                      sectionsSpace: 2,
                      centerSpaceRadius: 35,
                      sections: List.generate(districts.length, (i) {
                        final isTouched = i == _touchedIndexDistrict;
                        final radius = isTouched ? 68.0 : 58.0;
                        final district = districts[i];
                        final pct = (district.totalRevenue / totalRevenue * 100);

                        return PieChartSectionData(
                          color: colors[i % colors.length],
                          value: district.totalRevenue,
                          title: pct > 8 ? '${pct.toStringAsFixed(0)}%' : '',
                          radius: radius,
                          titleStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(districts.length, (i) {
                        final district = districts[i];
                        final pct = (district.totalRevenue / totalRevenue * 100);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: colors[i % colors.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      district.district,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '₹${_fmtRevenue(district.totalRevenue)} (${pct.toStringAsFixed(0)}%)',
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Monthly Trend ────────────────────────────────────────────────────────

  Widget _buildMonthlyTrend(ReportData data) {
    final stats = data.monthlyStats;
    if (stats.isEmpty) return const SizedBox.shrink();

    return _card(
      title: 'Monthly Order Trend',
      icon: Icons.trending_up,
      child: Column(
        children: stats.map((s) {
          final maxCount = stats.map((x) => x.count).fold(0, (a, b) => a > b ? a : b);
          final frac = maxCount == 0 ? 0.0 : s.count / maxCount;
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: Text(
                    s.month.split(' ').first,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF374151),
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: frac,
                      minHeight: 12,
                      backgroundColor: const Color(0xFFE5E7EB),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _blue.withOpacity(0.8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 35,
                  child: Text(
                    '${s.count}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111827),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── Reusable Card ────────────────────────────────────────────────────────

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: _blue),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _fmtRevenue(double n) {
    if (n >= 10000000) return '${(n / 10000000).toStringAsFixed(1)}Cr';
    if (n >= 100000) return '${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(0)}k';
    return n.toStringAsFixed(0);
  }
}

class _PieData {
  final String label;
  final int value;
  final Color color;
  const _PieData(this.label, this.value, this.color);
}
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _fmtNumber(int n) {
    if (n >= 1000) {
      return '${(n / 1000).toStringAsFixed(1)}k';
    }
    return '$n';
  }

  String _fmtRevenue(double n) {
    if (n >= 100000) return '₹${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '₹${(n / 1000).toStringAsFixed(0)}k';
    return '₹${n.toStringAsFixed(0)}';
  }
}

class _StatusEntry {
  final String label;
  final int count;
  final Color color;
  const _StatusEntry(this.label, this.count, this.color);
}
