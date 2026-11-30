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
  if (key.contains('diabetes')) return Icons.bloodtype_outlined;
  if (key.contains('heart')) return Icons.favorite_border;
  if (key.contains('liver')) return Icons.science_outlined;
  if (key.contains('kidney')) return Icons.water_drop_outlined;
  if (key.contains('stroke')) return Icons.psychology_outlined;
  if (key.contains('hypertension')) return Icons.speed;
  return Icons.monitor_heart_outlined;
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
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Health reports'),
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
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _buildChecksHeader(),
                _buildChecksGrid(data.models),
                const SizedBox(height: 32),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('My reports', style: AppText.section),
                ),
                const SizedBox(height: 12),
                // Search
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by disease',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: () {
                                searchController.clear();
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ),
                // Filters
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      FilterMenu(
                        label: 'Risk',
                        options: const ['All', 'High', 'Moderate', 'Low'],
                        selected: selectedRisk,
                        onSelected: (value) => setState(() => selectedRisk = value),
                      ),
                      const SizedBox(width: 8),
                      FilterMenu(
                        label: 'Sort',
                        options: const ['Recent', 'Oldest', 'Risk'],
                        selected: selectedSortBy,
                        onSelected: (value) => setState(() => selectedSortBy = value),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        reports.length == 1 ? '1 report' : '${reports.length} reports',
                        style: AppText.meta,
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
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Check your risk', style: AppText.section),
          SizedBox(height: 4),
          Text(
            'Answer a few questions and a model trained on research data '
            'estimates your risk. It is a screening aid, not a diagnosis.',
            style: AppText.secondary,
          ),
        ],
      ),
    );
  }

  Widget _buildChecksGrid(List<DiseaseModel> models) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.75,
        children: [
          for (final model in models)
            AppCard(
              onTap: () => _open(model),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(diseaseIcon(model.name), color: AppColors.inkSecondary, size: 20),
                      const Spacer(),
                      const Icon(Icons.chevron_right, color: AppColors.inkMuted, size: 20),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        model.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(fontWeight: FontWeight.w500),
                      ),
                      if (model.accuracy != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${(model.accuracy! * 100).round()}% test accuracy',
                          style: AppText.meta,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool noHistory) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          const Icon(Icons.description_outlined, size: 32, color: AppColors.inkMuted),
          const SizedBox(height: 12),
          Text(noHistory ? 'No reports yet' : 'No reports found', style: AppText.cardTitle),
          const SizedBox(height: 4),
          Text(
            noHistory
                ? 'Choose a check above to get your first report'
                : 'Try another disease or clear the filters',
            textAlign: TextAlign.center,
            style: AppText.secondary,
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(Prediction report) {
    final color = riskColor(report.riskLevel);
    final score = report.confidence;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: AppCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    diseaseIcon(report.disease),
                    color: AppColors.inkSecondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(report.disease, style: AppText.cardTitle),
                      const SizedBox(height: 2),
                      Text(formatDateTime(report.createdAt), style: AppText.meta),
                    ],
                  ),
                ),
                StatusChip(label: '${report.riskLevel} risk', color: color),
              ],
            ),
            const SizedBox(height: 12),
            Text(report.result, style: AppText.body),
            if (score != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: score / 100,
                        minHeight: 4,
                        color: color,
                        backgroundColor: AppColors.raised,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 56,
                    child: Text(
                      '$score/100',
                      textAlign: TextAlign.end,
                      style: AppText.figure.copyWith(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportDetailScreen(report: report),
                  ),
                ),
                child: const Text('View details'),
              ),
            ),
          ],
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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Report details'),
        titleSpacing: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          RiskResultPanel(
            eyebrow: '${report.disease}  ·  ${formatDateTime(report.createdAt)}',
            riskLevel: report.riskLevel,
            score: report.confidence,
            advice: _advice,
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Report information', style: AppText.cardTitle),
                const SizedBox(height: 8),
                _row('Check', report.disease),
                _row('Result', report.result),
                _row('Date', formatDateTime(report.createdAt)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const NoteBox(
            text: 'This is a statistical estimate from a machine-learning model '
                'trained on a public research dataset. It is not a diagnosis. '
                'Please consult a doctor about your results.',
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DoctorListScreen()),
            ),
            icon: const Icon(Icons.medical_services_outlined, size: 18),
            label: const Text('Find a doctor'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) =>
      InfoRow(label: label, value: value, labelWidth: 80);
}
