import 'package:flutter/material.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/PredictionScreen.dart';
import 'package:hospital/models/prediction.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/widgets/common.dart';

/// Health reports: the six disease-risk checks the trained models cover, and
/// the patient's earlier results with search, a risk filter and sorting.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsData {
  const _ReportsData(this.models, this.history);

  final List<DiseaseModel> models;
  final List<Prediction> history;
}

IconData diseaseIcon(String name) {
  final key = name.toLowerCase();
  if (key.contains('diabetes')) return Icons.bloodtype;
  if (key.contains('heart')) return Icons.favorite;
  if (key.contains('liver')) return Icons.science;
  if (key.contains('kidney')) return Icons.water_drop;
  if (key.contains('stroke')) return Icons.psychology;
  if (key.contains('hypertension')) return Icons.speed;
  return Icons.monitor_heart;
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _riskOrder = {'High': 0, 'Moderate': 1, 'Low': 2};

  final searchController = TextEditingController();
  late Future<_ReportsData> _data;
  String selectedRisk = 'All';
  String selectedSortBy = 'Recent';

  @override
  void initState() {
    super.initState();
    _data = _fetch();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<_ReportsData> _fetch() async {
    // Both requests run at once; Future.wait rethrows the first failure
    final models = HealthNovaApi.predictionModels();
    final history = HealthNovaApi.myPredictions();
    await Future.wait<Object>([models, history]);
    return _ReportsData(await models, await history);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final next = _fetch();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder
    }
  }

  Future<void> _open(DiseaseModel model) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PredictionScreen(model: model)),
    );
    // A new result may have been added
    if (mounted) _load();
  }

  List<Prediction> _filter(List<Prediction> history) {
    final query = searchController.text.trim().toLowerCase();
    final result = history.where((prediction) {
      final matchesSearch =
          query.isEmpty || prediction.disease.toLowerCase().contains(query);
      final matchesRisk =
          selectedRisk == 'All' || prediction.riskLevel == selectedRisk;
      return matchesSearch && matchesRisk;
    }).toList();

    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    switch (selectedSortBy) {
      case 'Oldest':
        result.sort((a, b) => (a.createdAt ?? epoch).compareTo(b.createdAt ?? epoch));
        break;
      case 'Risk':
        result.sort((a, b) =>
            (_riskOrder[a.riskLevel] ?? 3).compareTo(_riskOrder[b.riskLevel] ?? 3));
        break;
      default:
        result.sort((a, b) => (b.createdAt ?? epoch).compareTo(a.createdAt ?? epoch));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue[50],
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Health Reports'),
        backgroundColor: Colors.blue[400],
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.white, fontSize: 24),
        elevation: 0,
      ),
      body: FutureBuilder<_ReportsData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            return ErrorView(message: errorText(snapshot.error!), onRetry: _load);
          }
          final data = snapshot.data!;
          final reports = _filter(data.history);

          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _buildChecksHeader(),
                _buildChecksGrid(data.models),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'My Reports',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[900],
                    ),
                  ),
                ),
                // Search
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextField(
                    controller: searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by disease...',
                      prefixIcon: const Icon(Icons.search, color: Colors.blue),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                searchController.clear();
                                setState(() {});
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                // Filters
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      _buildFilterDropdown(
                        'Risk',
                        const ['All', 'High', 'Moderate', 'Low'],
                        selectedRisk,
                        (value) => setState(() => selectedRisk = value),
                      ),
                      const SizedBox(width: 8),
                      _buildFilterDropdown(
                        'Sort',
                        const ['Recent', 'Oldest', 'Risk'],
                        selectedSortBy,
                        (value) => setState(() => selectedSortBy = value),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green[100],
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.green[300]!),
                        ),
                        child: Text(
                          reports.length == 1 ? '1 Report' : '${reports.length} Reports',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green[800],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (reports.isEmpty)
                  _buildEmptyState(data.history.isEmpty)
                else
                  for (final report in reports) _buildReportCard(report),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildChecksHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.blue[400],
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Check your risk',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Answer a few questions and a trained machine-learning model '
            'estimates your risk. It is a screening aid, not a diagnosis.',
            style: TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildChecksGrid(List<DiseaseModel> models) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.9,
        children: [
          for (final model in models)
            Card(
              elevation: 3,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _open(model),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.blue[50],
                            child: Icon(diseaseIcon(model.name),
                                color: Colors.blue, size: 18),
                          ),
                          const Spacer(),
                          const Icon(Icons.chevron_right, color: Colors.grey),
                        ],
                      ),
                      Text(
                        model.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      if (model.accuracy != null)
                        Text(
                          'Model accuracy ${(model.accuracy! * 100).round()}%',
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown(
    String label,
    List<String> options,
    String selectedValue,
    ValueChanged<String> onSelected,
  ) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      itemBuilder: (context) {
        return options.map((choice) {
          return PopupMenuItem<String>(
            value: choice,
            child: Row(
              children: [
                if (choice == selectedValue)
                  const Icon(Icons.check, color: Colors.blue, size: 20),
                if (choice == selectedValue) const SizedBox(width: 8),
                Text(choice),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey[400]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            const SizedBox(width: 4),
            Text(
              selectedValue,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.blue[700],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool noHistory) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Icon(Icons.file_present, size: 70, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            noHistory ? 'No reports yet' : 'No reports found',
            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
          ),
          const SizedBox(height: 8),
          Text(
            noHistory
                ? 'Choose a check above to get your first report'
                : 'Try adjusting your filters or search',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(Prediction report) {
    final color = riskColor(report.riskLevel);
    final probability = report.confidence;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report)),
          ),
          child: Column(
            children: [
              // Header with type and risk
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  border: Border(
                    bottom: BorderSide(color: color.withValues(alpha: 0.3)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(diseaseIcon(report.disease), color: Colors.blue[600], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.disease,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                          Text(
                            formatDateTime(report.createdAt),
                            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                    StatusChip(label: '${report.riskLevel} risk', color: color),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.result,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    if (probability != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: probability / 100,
                                minHeight: 8,
                                color: color,
                                backgroundColor: Colors.grey[200],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$probability%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReportDetailScreen(report: report),
                          ),
                        ),
                        icon: const Icon(Icons.visibility, size: 18),
                        label: const Text('View Details'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One stored risk check, with what it means and what to do next.
class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({super.key, required this.report});

  final Prediction report;

  String get _advice {
    switch (report.riskLevel) {
      case 'High':
        return 'Your answers look similar to people who had this condition. '
            'Please book a consultation with a doctor soon.';
      case 'Moderate':
        return 'Some of your values are in a range linked to this condition. '
            'Consider discussing them with a doctor.';
      default:
        return 'Your answers look similar to people without this condition. '
            'Keep up regular check-ups.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = riskColor(report.riskLevel);
    final probability = report.confidence;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue[400],
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Report Details', style: TextStyle(color: Colors.white)),
        centerTitle: true,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Icon(diseaseIcon(report.disease), color: color, size: 44),
                const SizedBox(height: 8),
                Text(
                  report.disease,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  '${report.riskLevel} risk',
                  style: TextStyle(
                    fontSize: 18,
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (probability != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: probability / 100,
                      minHeight: 10,
                      color: color,
                      backgroundColor: Colors.grey[200],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Estimated probability: $probability%'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Report Information',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _row('Check', report.disease),
                  _row('Result', report.result),
                  _row('Date', formatDateTime(report.createdAt)),
                  const SizedBox(height: 8),
                  const Text(
                    'What this means',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(_advice),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber[200]!),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Colors.orange),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This is a statistical estimate from a machine-learning model '
                    'trained on a public research dataset. It is not a diagnosis. '
                    'Please consult a doctor about your results.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DoctorListScreen()),
            ),
            icon: const Icon(Icons.medical_services),
            label: const Text('Find a doctor'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: TextStyle(color: Colors.grey[600])),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
