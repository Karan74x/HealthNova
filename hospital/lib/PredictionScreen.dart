import 'package:flutter/material.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/models/prediction.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/widgets/common.dart';

/// The form for one disease, built from the fields the model expects, and
/// the result once it has run.
class PredictionScreen extends StatefulWidget {
  const PredictionScreen({super.key, required this.model});

  final DiseaseModel model;

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _numbers = {};
  final Map<String, String?> _choices = {};
  bool _running = false;
  PredictionOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    for (final field in widget.model.features) {
      if (field.isSelect) {
        _choices[field.name] = null;
      } else {
        _numbers[field.name] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _numbers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _plain(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  String? _validateNumber(FeatureField field, String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return field.required ? 'Please fill this in' : null;
    final value = double.tryParse(text);
    if (value == null) return 'Enter a number';
    final min = field.min;
    final max = field.max;
    if (min != null && value < min) return 'Must be at least ${_plain(min)}';
    if (max != null && value > max) return 'Must be at most ${_plain(max)}';
    return null;
  }

  /// Field values in the shape the backend expects; blank optional fields
  /// are left out and the model fills them in.
  Map<String, dynamic> _inputs() {
    final inputs = <String, dynamic>{};
    for (final field in widget.model.features) {
      if (field.isSelect) {
        final choice = _choices[field.name];
        if (choice != null && choice.isNotEmpty) inputs[field.name] = choice;
      } else {
        final text = _numbers[field.name]!.text.trim();
        final value = double.tryParse(text);
        if (value != null) {
          inputs[field.name] = value == value.roundToDouble() ? value.toInt() : value;
        }
      }
    }
    return inputs;
  }

  Future<void> _run() async {
    if (!_formKey.currentState!.validate()) {
      showMessage(context, 'Please check the highlighted fields.', error: true);
      return;
    }

    setState(() => _running = true);
    try {
      final outcome = await HealthNovaApi.predict(widget.model.key, _inputs());
      if (!mounted) return;
      setState(() {
        _outcome = outcome;
        _running = false;
      });
    } catch (error) {
      if (!mounted) return;
      showMessage(context, errorText(error), error: true);
      setState(() => _running = false);
    }
  }

  void _checkAgain() {
    setState(() => _outcome = null);
  }

  String _label(FeatureField field) {
    final unit = field.unit.isNotEmpty ? ' (${field.unit})' : '';
    return '${field.label}$unit';
  }

  String? _helper(FeatureField field) {
    final parts = <String>[];
    if (!field.isSelect && field.min != null && field.max != null) {
      parts.add('${_plain(field.min!)}–${_plain(field.max!)}');
    }
    if (field.help.isNotEmpty) parts.add(field.help);
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Widget _numberField(FeatureField field) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: _numbers[field.name],
        keyboardType: TextInputType.numberWithOptions(decimal: !field.wholeNumber),
        textInputAction: TextInputAction.next,
        validator: (value) => _validateNumber(field, value),
        decoration: InputDecoration(
          labelText: _label(field),
          helperText: _helper(field),
          helperMaxLines: 2,
        ),
      ),
    );
  }

  Widget _selectField(FeatureField field) {
    final items = <DropdownMenuItem<String>>[
      if (!field.required)
        const DropdownMenuItem<String>(value: '', child: Text('Not sure')),
      for (final option in field.options)
        DropdownMenuItem<String>(value: option.value, child: Text(option.label)),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: FormField<String>(
        initialValue: _choices[field.name],
        validator: (value) =>
            field.required && (value == null || value.isEmpty) ? 'Please choose one' : null,
        builder: (state) => InputDecorator(
          isEmpty: false,
          decoration: InputDecoration(
            labelText: _label(field),
            helperText: _helper(field),
            helperMaxLines: 2,
            errorText: state.errorText,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: state.value,
              isDense: true,
              isExpanded: true,
              hint: Text(field.required ? 'Choose' : 'Not sure'),
              items: items,
              onChanged: (value) {
                state.didChange(value);
                _choices[field.name] = value;
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final mandatory = widget.model.features.where((field) => field.required).toList();
    final optional = widget.model.features.where((field) => !field.required).toList();

    Widget fieldFor(FeatureField field) =>
        field.isSelect ? _selectField(field) : _numberField(field);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final field in mandatory) fieldFor(field),
          if (optional.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 16, bottom: 4),
              child: Text('Optional details', style: AppText.section),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Fill in what you know from recent test reports. Anything left '
                'blank is estimated from typical values.',
                style: AppText.secondary,
              ),
            ),
            for (final field in optional) fieldFor(field),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _running ? null : _run,
              icon: _running
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.analytics_outlined, size: 18),
              label: Text(_running ? 'Checking…' : 'Check my risk'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _result(PredictionOutcome outcome) {
    final prediction = outcome.prediction;
    final score = prediction.confidence;

    final String advice;
    switch (prediction.riskLevel) {
      case 'High':
        advice = 'Your answers look similar to people who had this condition. '
            'Please book a consultation with a doctor soon.';
        break;
      case 'Moderate':
        advice = 'Some of your answers are linked with this condition. '
            'A check-up with a doctor is a good idea.';
        break;
      default:
        advice = 'Your answers look similar to people who did not have this '
            'condition. Keep up regular check-ups.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RiskResultPanel(
          eyebrow: widget.model.name,
          riskLevel: prediction.riskLevel,
          score: score,
          detail: prediction.result,
          advice: advice,
        ),
        const SizedBox(height: 16),
        NoteBox(text: outcome.disclaimer),
        const SizedBox(height: 24),
        if (prediction.riskLevel != 'Low') ...[
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DoctorListScreen()),
              );
            },
            icon: const Icon(Icons.medical_services_outlined, size: 18),
            label: const Text('Find a doctor'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          onPressed: _checkAgain,
          child: const Text('Check again with different values'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final outcome = _outcome;
    final accuracy = model.accuracy;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(model.name),
        titleSpacing: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (outcome == null) ...[
            Text(model.description, style: AppText.body),
            if (accuracy != null) ...[
              const SizedBox(height: 4),
              Text(
                'Model accuracy on unseen test data: ${(accuracy * 100).round()}%',
                style: AppText.meta,
              ),
            ],
            const SizedBox(height: 24),
            _form(),
          ] else
            _result(outcome),
        ],
      ),
    );
  }
}
