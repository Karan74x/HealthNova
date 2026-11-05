import 'package:flutter/material.dart';
import 'package:hospital/DoctorListScreen.dart';
import 'package:hospital/Login_screen.dart';
import 'package:hospital/models/appointment.dart';
import 'package:hospital/models/doctor.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/services/session.dart';
import 'package:hospital/widgets/common.dart';

/// Tab indexes in bottom_screen, so Home can switch tabs.
const int doctorsTab = 1;
const int appointmentsTab = 2;
const int reportsTab = 3;
const int profileTab = 4;

class _HomeData {
  const _HomeData(this.doctors, this.appointments);

  final List<Doctor> doctors;
  final List<Appointment> appointments;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final void Function(int index) onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final searchController = TextEditingController();
  late Future<_HomeData> _data;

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

  Future<_HomeData> _fetch() async {
    // Both requests run at once; Future.wait rethrows the first failure
    final doctors = HealthNovaApi.doctors();
    final appointments = HealthNovaApi.myAppointments();
    await Future.wait<Object>([doctors, appointments]);
    return _HomeData(await doctors, await appointments);
  }

  Future<void> _refresh() async {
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

  void _openDoctors(String search) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DoctorListScreen(initialSearch: search.trim()),
      ),
    );
  }

  Future<void> _openDoctor(Doctor doctor) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DoctorProfileScreen(doctor: doctor)),
    );
    // A booking may have been made
    if (mounted) _refresh();
  }

  String get _initials {
    final source = Session.displayName.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length > 1) return (parts[0][0] + parts[1][0]).toUpperCase();
    return source[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text(
          'HealthNova',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'My appointments',
            onPressed: () => widget.onOpenTab(appointmentsTab),
            icon: const Icon(Icons.notifications_none, color: Colors.black),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _buildDrawer(context),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<_HomeData>(
          future: _data,
          builder: (context, snapshot) {
            final data = snapshot.data;
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _buildGreetingHeader(),
                const SizedBox(height: 12),
                _buildSearchBar(),
                const SizedBox(height: 20),
                _buildBannerCarousel(),
                const SizedBox(height: 24),
                if (snapshot.connectionState != ConnectionState.done)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: LoadingView(),
                  )
                else if (snapshot.hasError)
                  ErrorView(message: errorText(snapshot.error!), onRetry: _refresh)
                else ...[
                  _buildUpcomingSection(data!.appointments),
                  const SizedBox(height: 24),
                  _buildCategoriesSection(data.doctors),
                  const SizedBox(height: 24),
                  _buildAllDoctorsSection(data.doctors),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  // ==================== DRAWER ====================
  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _buildDrawerHeader(),
            const SizedBox(height: 10),
            _buildDrawerMenuItem(
              icon: Icons.home,
              title: 'Home',
              onTap: () => Navigator.pop(context),
            ),
            _buildDrawerMenuItem(
              icon: Icons.medical_services,
              title: 'Find a Doctor',
              onTap: () => _switchTab(doctorsTab),
            ),
            FutureBuilder<_HomeData>(
              future: _data,
              builder: (context, snapshot) {
                final upcoming = snapshot.data?.appointments
                        .where((appointment) => appointment.isUpcoming)
                        .length ??
                    0;
                return _buildDrawerMenuItem(
                  icon: Icons.calendar_today,
                  title: 'My Appointments',
                  badge: upcoming > 0 ? '$upcoming' : null,
                  onTap: () => _switchTab(appointmentsTab),
                );
              },
            ),
            _buildDrawerMenuItem(
              icon: Icons.monitor_heart,
              title: 'Health Reports',
              onTap: () => _switchTab(reportsTab),
            ),
            _buildDrawerMenuItem(
              icon: Icons.person,
              title: 'My Profile',
              onTap: () => _switchTab(profileTab),
            ),
            const Divider(height: 20, thickness: 1, indent: 16, endIndent: 16),
            _buildDrawerMenuItem(
              icon: Icons.logout,
              title: 'Logout',
              isLogout: true,
              onTap: _showLogoutDialog,
            ),
            const SizedBox(height: 20),
            _buildDrawerFooter(),
          ],
        ),
      ),
    );
  }

  void _switchTab(int index) {
    Navigator.pop(context);
    widget.onOpenTab(index);
  }

  Widget _buildDrawerHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue[600]!, Colors.blue[400]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white,
            child: Text(
              _initials,
              style: TextStyle(
                color: Colors.blue[700],
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Session.displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Session.email,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerMenuItem({
    required IconData icon,
    required String title,
    String? badge,
    required VoidCallback onTap,
    bool isLogout = false,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(
        icon,
        color: isLogout ? Colors.red : Colors.grey[700],
        size: 22,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: isLogout ? Colors.red : Colors.black87,
        ),
      ),
      trailing: badge != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badge,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          : Icon(Icons.arrow_forward_ios, size: 12, color: Colors.grey[400]),
      onTap: onTap,
      hoverColor: Colors.blue.withValues(alpha: 0.1),
    );
  }

  Widget _buildDrawerFooter() {
    return Column(
      children: [
        Text(
          'HealthNova',
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text('v1.0.0', style: TextStyle(color: Colors.grey[400], fontSize: 11)),
      ],
    );
  }

  Future<void> _showLogoutDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await Session.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  // ==================== GREETING HEADER ====================
  Widget _buildGreetingHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        children: [
          InitialsAvatar(initials: _initials, radius: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hi, welcome back',
                  style: TextStyle(color: Colors.blue, fontSize: 16),
                ),
                Text(
                  Session.displayName,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== SEARCH BAR ====================
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: TextField(
        controller: searchController,
        textInputAction: TextInputAction.search,
        onSubmitted: _openDoctors,
        decoration: InputDecoration(
          hintText: 'Search doctor, speciality or hospital',
          hintStyle: const TextStyle(color: Colors.grey),
          prefixIcon: const Icon(Icons.search, color: Colors.grey),
          suffixIcon: IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.tune, color: Colors.blue),
            onPressed: () => _openDoctors(searchController.text),
          ),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.blue, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  // ==================== BANNER CAROUSEL ====================
  Widget _buildBannerCarousel() {
    final banners = [
      (
        title: 'Book a Specialist',
        text: 'Request an appointment with a HealthNova doctor in a few taps.',
        action: 'Book Now',
        icon: Icons.medical_services,
        colors: [Colors.blue[600]!, Colors.blue[300]!],
        tab: doctorsTab,
      ),
      (
        title: 'Check Your Health Risk',
        text: 'Six screening checks powered by trained machine-learning models.',
        action: 'Start Check',
        icon: Icons.monitor_heart,
        colors: [Colors.teal[600]!, Colors.teal[300]!],
        tab: reportsTab,
      ),
    ];

    return SizedBox(
      height: 160,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: banners.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final banner = banners[index];
          return Container(
            width: 300,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: banner.colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: banner.colors.first.withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -20,
                  top: -20,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Icon(
                    banner.icon,
                    size: 56,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            banner.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 190,
                            child: Text(
                              banner.text,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () => widget.onOpenTab(banner.tab),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                        ),
                        child: Text(
                          banner.action,
                          style: TextStyle(
                            color: banner.colors.first,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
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
    );
  }

  Widget _sectionTitle(String title, {VoidCallback? onSeeAll}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: const Text('See All')),
        ],
      ),
    );
  }

  // ==================== UPCOMING APPOINTMENT ====================
  Widget _buildUpcomingSection(List<Appointment> appointments) {
    final upcoming = appointments
        .where((appointment) => appointment.isUpcoming)
        .toList()
      ..sort((a, b) => a.date!.compareTo(b.date!));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Upcoming Appointment',
          onSeeAll: () => widget.onOpenTab(appointmentsTab),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: upcoming.isEmpty
              ? Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.event_available, color: Colors.blue),
                    title: const Text('No upcoming appointments'),
                    subtitle: const Text('Book a doctor in a few taps.'),
                    trailing: TextButton(
                      onPressed: () => widget.onOpenTab(doctorsTab),
                      child: const Text('Book'),
                    ),
                  ),
                )
              : _NextAppointmentCard(
                  appointment: upcoming.first,
                  onTap: () => widget.onOpenTab(appointmentsTab),
                ),
        ),
      ],
    );
  }

  // ==================== CATEGORIES SECTION ====================
  Widget _buildCategoriesSection(List<Doctor> doctors) {
    final categories = doctors
        .map((doctor) => doctor.specialization)
        .where((specialization) => specialization.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    if (categories.isEmpty) return const SizedBox.shrink();

    final palette = [
      [Colors.indigo[400]!, Colors.indigo[600]!],
      [Colors.pink[300]!, Colors.pink[500]!],
      [Colors.teal[400]!, Colors.teal[600]!],
      [Colors.orange[400]!, Colors.orange[700]!],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Categories', onSeeAll: () => widget.onOpenTab(doctorsTab)),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final count = doctors
                  .where((doctor) => doctor.specialization == categories[index])
                  .length;
              return _buildCategoryCard(
                title: categories[index],
                subtitle: count == 1 ? '1 doctor' : '$count doctors',
                colors: palette[index % palette.length],
                onTap: () => _openDoctors(categories[index]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.last.withValues(alpha: 0.2),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== ALL DOCTORS SECTION ====================
  Widget _buildAllDoctorsSection(List<Doctor> doctors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('All Doctors', onSeeAll: () => widget.onOpenTab(doctorsTab)),
        if (doctors.isEmpty)
          const EmptyView(
            icon: Icons.person_search,
            message: 'No doctors have been added yet.',
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Column(
              children: [
                for (final doctor in doctors.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: _buildDoctorCard(doctor),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDoctorCard(Doctor doctor) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDoctor(doctor),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              InitialsAvatar(initials: doctor.initials, radius: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.displayName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      doctor.specialization,
                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.work, color: Colors.amber[700], size: 14),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${doctor.experience} years • ${doctor.hospital}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            doctor.availability.isEmpty
                                ? doctor.feeLabel
                                : doctor.availability,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[700],
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => _openDoctor(doctor),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Book',
                            style: TextStyle(fontSize: 12, color: Colors.white),
                          ),
                        ),
                      ],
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

class _NextAppointmentCard extends StatelessWidget {
  const _NextAppointmentCard({required this.appointment, required this.onTap});

  final Appointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final doctor = appointment.doctor;
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              InitialsAvatar(initials: doctor?.initials ?? 'DR'),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor?.displayName ?? 'Doctor',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      doctor?.specialization ?? '',
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${formatDate(appointment.date)} · ${appointment.time}',
                      style: TextStyle(
                        color: Colors.green[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: appointment.status,
                color: statusColor(appointment.status),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
