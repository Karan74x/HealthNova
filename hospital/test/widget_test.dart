import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hospital/AppointmentScreen.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/Login_screen.dart';
import 'package:hospital/ReportsScreen.dart';
import 'package:hospital/models/appointment.dart';
import 'package:hospital/models/doctor.dart';
import 'package:hospital/models/prediction.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/services/session.dart';

/// A token with the given expiry, shaped like the backend's JWTs.
String tokenExpiringAt(DateTime when) {
  String part(Map<String, dynamic> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'userId': 'abc', 'role': 'patient', 'exp': when.millisecondsSinceEpoch ~/ 1000})}.'
      'signature';
}

void main() {
  testWidgets('login form asks for email and password', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pump();

    expect(find.text('Please enter email'), findsOneWidget);
    expect(find.text('Please enter password'), findsOneWidget);
  });

  test('a doctor from GET /api/patient/doctors is read correctly', () {
    final doctor = Doctor.fromJson({
      '_id': 'd1',
      'user': {'name': 'Meera Shah', 'email': 'meera@example.com'},
      'specialization': 'Endocrinologist',
      'qualification': 'MBBS, MD',
      'experience': 8,
      'hospital': 'Sunrise Diabetes Centre',
      'fee': 600,
      'availability': 'Mon-Fri 10-2',
    });

    expect(doctor.displayName, 'Dr. Meera Shah');
    expect(doctor.initials, 'MS');
    expect(doctor.feeLabel, '₹600');
    expect(doctor.experience, 8);
  });

  test('an appointment keeps its doctor and status', () {
    final appointment = Appointment.fromJson({
      '_id': 'a1',
      'doctor': {
        '_id': 'd1',
        'user': {'name': 'Dr Alex Doe'},
        'specialization': 'Cardiologist',
      },
      'date': '2099-01-15T12:00:00.000Z',
      'time': '10:30 AM',
      'status': 'Pending',
    });

    expect(appointment.doctor?.displayName, 'Dr Alex Doe');
    expect(appointment.isPending, isTrue);
    expect(appointment.isUpcoming, isTrue);
    expect(appointment.date?.day, 15);
  });

  test('a disease form is built from the prediction service fields', () {
    final model = DiseaseModel.fromJson({
      'key': 'heart',
      'name': 'Heart Disease',
      'metrics': {'accuracy': 0.869},
      'features': [
        {'name': 'age', 'label': 'Age', 'kind': 'number', 'min': 18, 'max': 100, 'step': 1, 'required': true},
        {'name': 'bmi', 'label': 'BMI', 'kind': 'number', 'min': 10, 'max': 70, 'step': 0.1, 'required': false},
        {
          'name': 'sex',
          'label': 'Sex',
          'kind': 'select',
          'required': true,
          'options': [
            {'value': 'male', 'label': 'Male'},
            {'value': 'female', 'label': 'Female'},
          ],
        },
      ],
    });

    expect(model.features.length, 3);
    expect(model.features[0].wholeNumber, isTrue);
    expect(model.features[1].wholeNumber, isFalse);
    expect(model.features[1].required, isFalse);
    expect(model.features[2].isSelect, isTrue);
    expect(model.features[2].options.map((option) => option.value), ['male', 'female']);
  });

  test('booking dates are sent as a plain calendar day', () {
    expect(HealthNovaApi.dateOnly(DateTime(2026, 3, 7, 18, 45)), '2026-03-07');
  });

  test('expired tokens are recognised', () {
    final now = DateTime.now();
    expect(Session.isExpired(tokenExpiringAt(now.add(const Duration(days: 7)))), isFalse);
    expect(Session.isExpired(tokenExpiringAt(now.subtract(const Duration(minutes: 1)))), isTrue);
    expect(Session.isExpired('not-a-token'), isTrue);
  });

  final sampleDoctor = Doctor.fromJson({
    '_id': 'd1',
    'user': {'name': 'Dr Alex Doe', 'email': 'alex@example.com'},
    'specialization': 'Cardiologist',
    'qualification': 'MBBS, MD, DM',
    'experience': 12,
    'hospital': 'City Care Hospital',
    'fee': 500,
    'availability': 'Mon-Fri, 10:00-14:00',
  });

  testWidgets('doctor profile shows the details from the backend', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DoctorProfileScreen(doctor: sampleDoctor)));

    expect(find.text('Dr Alex Doe'), findsOneWidget);
    expect(find.text('Cardiologist'), findsOneWidget);
    expect(find.text('MBBS, MD, DM'), findsOneWidget);
    expect(find.text('City Care Hospital'), findsOneWidget);
    expect(find.text('12 yrs'), findsOneWidget);
    expect(find.text('Book Appointment'), findsOneWidget);
  });

  testWidgets('booking asks for a date and a time before sending', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookAppointmentScreen(doctor: sampleDoctor)));

    expect(find.text('₹500'), findsOneWidget);
    await tester.ensureVisible(find.text('Request Appointment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request Appointment'));
    await tester.pump();

    expect(find.text('Please choose a date and a time.'), findsOneWidget);
  });

  Doctor doctorWithSchedule(List<int> weekdays) => Doctor.fromJson({
        '_id': 'd2',
        'user': {'name': 'Dr John Doe'},
        'availability': 'Mon-Sat, 16:00-19:00',
        'schedule': {'weekdays': weekdays, 'startMinutes': 960, 'endMinutes': 1140},
      });

  test('slots follow the doctor\'s hours and end at closing time', () {
    expect(doctorWithSchedule([1]).schedule!.slots, [
      '04:00 PM', '04:30 PM', '05:00 PM', '05:30 PM', '06:00 PM', '06:30 PM',
    ]);
    final morning = DoctorSchedule.fromJson({
      'weekdays': [1],
      'startMinutes': 690,
      'endMinutes': 780,
    });
    expect(morning!.slots, ['11:30 AM', '12:00 PM', '12:30 PM']);
  });

  test('a schedule that makes no sense is ignored', () {
    expect(DoctorSchedule.fromJson(null), isNull);
    expect(DoctorSchedule.fromJson('Mon-Fri'), isNull);
    expect(DoctorSchedule.fromJson({'weekdays': <int>[], 'startMinutes': 600, 'endMinutes': 840}), isNull);
    expect(DoctorSchedule.fromJson({'weekdays': [9], 'startMinutes': 600, 'endMinutes': 840}), isNull);
    expect(DoctorSchedule.fromJson({'weekdays': [1], 'startMinutes': 840, 'endMinutes': 600}), isNull);
  });

  testWidgets('booking offers only the times within the doctor\'s hours', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: BookAppointmentScreen(doctor: doctorWithSchedule([1, 2, 3]))),
    );

    expect(find.text('04:00 PM'), findsOneWidget);
    expect(find.text('06:30 PM'), findsOneWidget);
    expect(find.text('09:00 AM'), findsNothing);
    expect(find.text('07:00 PM'), findsNothing);
  });

  testWidgets('a doctor whose hours could not be read keeps the usual times', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookAppointmentScreen(doctor: sampleDoctor)));

    expect(find.text('09:00 AM'), findsOneWidget);
    expect(find.text('05:30 PM'), findsOneWidget);
  });

  testWidgets('the calendar opens on a working day and blocks days off', (tester) async {
    // Only today's weekday, so the next working day is a whole week away
    final now = DateTime.now();
    final doctor = doctorWithSchedule([now.weekday]);
    await tester.pumpWidget(MaterialApp(home: BookAppointmentScreen(doctor: doctor)));

    await tester.ensureVisible(find.text('Select a date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select a date'));
    await tester.pumpAndSettle();

    final picker = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(picker.initialDate, DateTime(now.year, now.month, now.day + 7));
    expect(picker.selectableDayPredicate!(DateTime(now.year, now.month, now.day + 1)), isFalse);
    expect(picker.selectableDayPredicate!(DateTime(now.year, now.month, now.day + 14)), isTrue);
  });

  testWidgets('appointment details show the status and the reason', (tester) async {
    final appointment = Appointment.fromJson({
      '_id': 'a1',
      'doctor': {
        '_id': 'd1',
        'user': {'name': 'Dr Alex Doe'},
        'specialization': 'Cardiologist',
        'hospital': 'City Care Hospital',
        'fee': 500,
      },
      'date': '2099-01-15T12:00:00.000Z',
      'time': '10:30 AM',
      'reason': 'Follow-up',
      'status': 'Approved',
    });
    await tester.pumpWidget(
      MaterialApp(home: AppointmentDetailScreen(appointment: appointment)),
    );

    expect(find.text('Status: Approved'), findsOneWidget);
    expect(find.text('Follow-up'), findsOneWidget);
    expect(find.text('10:30 AM'), findsOneWidget);
  });

  testWidgets('a stored risk check shows its risk level and score', (tester) async {
    final report = Prediction.fromJson({
      '_id': 'p1',
      'disease': 'Diabetes',
      'result': 'High risk of diabetes',
      'riskLevel': 'High',
      'confidence': 77,
      'createdAt': '2026-10-20T16:16:00.000Z',
    });
    await tester.pumpWidget(MaterialApp(home: ReportDetailScreen(report: report)));

    expect(find.text('High risk'), findsOneWidget);
    expect(find.text('Risk score: 77 out of 100'), findsOneWidget);
    expect(find.textContaining('It is not your chance'), findsOneWidget);
    expect(find.textContaining('probability'), findsNothing);
    await tester.scrollUntilVisible(find.text('Find a doctor'), 200);
    expect(find.text('Find a doctor'), findsOneWidget);
  });
}
