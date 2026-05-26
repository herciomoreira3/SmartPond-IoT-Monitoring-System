// screens/manual_screen.dart

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Sensor Parameters'),
              Tab(text: 'App Usage'),
            ],
            labelColor: Colors.blue.shade700,
            unselectedLabelColor: Colors.grey.shade600,
            indicatorColor: Colors.blue.shade700,
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [_SensorParametersTab(), _AppUsageTab()],
            ),
          ),
        ],
      ),
    );
  }
}

// Tab 1: Sensor Parameters (fokus KHUSUS Nile tilapia)
class _SensorParametersTab extends StatelessWidget {
  const _SensorParametersTab();

  Future<void> _launchUrl(BuildContext context, String url) async {
    final Uri uri = Uri.parse(url);

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuka link:\n$url\nError: $e'),
            duration: const Duration(seconds: 4),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
      debugPrint('Error launching URL: $e');
    }
  }

  Widget _buildReferenceLink(BuildContext context, String text, String url) {
    return GestureDetector(
      onTap: () => _launchUrl(context, url),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.blue,
          decoration: TextDecoration.underline,
          fontSize: 14,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sensor Parameters for Nile Tilapia (Oreochromis niloticus) Farming',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'This section provides key water and environmental parameters monitored by the SmartPond app, specifically optimized for Nile tilapia (Oreochromis niloticus). These ranges, based on FAO and scientific studies on Nile tilapia, are essential for optimal growth, health, disease resistance, and high yield in aquaculture.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'Water Temperature (°C)',
            description:
                'Water temperature is the most critical parameter for Nile tilapia, directly affecting metabolism, feed intake, growth rate, and oxygen demand. This tropical species performs best in warm water.',
            optimal:
                'Optimal: 26–32°C (best growth at 27–30°C)\nPreferred: 25–30°C\nLethal low: 11–13°C\nLethal high: ~42°C',
            reference: 'FAO - Cultured Aquatic Species: Oreochromis niloticus',
            link:
                'https://www.fao.org/fishery/en/culturedspecies/oreochromis_niloticus',
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'Air Temperature (°C)',
            description:
                'Air temperature influences water temperature and evaporation in open ponds for Nile tilapia farming. Stable air conditions help maintain optimal water temperature.',
            optimal:
                'Optimal: 24–32°C (to support water temperature in the preferred range for Nile tilapia)',
            reference: 'FAO - Improving Pond Water Quality for Fish Culture',
            link:
                'https://www.fao.org/fishery/static/FAO_Training/FAO_Training/General/x6709e/x6709e02.htm',
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'Humidity (%)',
            description:
                'In tropical pond farming of Nile tilapia, high humidity reduces evaporation, helping stabilize water levels and quality in open systems.',
            optimal:
                'Optimal: 60–90% (typical in tropical regions to minimize evaporation stress)',
            reference: 'FAO - Improving Pond Water Quality for Fish Culture',
            link:
                'https://www.fao.org/fishery/static/FAO_Training/FAO_Training/General/x6709e/x6709e02.htm',
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'pH',
            description:
                'pH affects physiology, nutrient availability, and toxicity in Nile tilapia. This species is tolerant but performs best in neutral to slightly alkaline water.',
            optimal: 'Optimal: 6.5–9.0 (ideal 7–8 for best growth and health)',
            reference: 'FAO - Improving Pond Water Quality for Fish Culture',
            link:
                'https://www.fao.org/fishery/static/FAO_Training/FAO_Training/General/x6709e/x6709e02.htm',
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'TDS (Total Dissolved Solids, ppm)',
            description:
                'TDS indicates mineral content. Freshwater strains of Nile tilapia prefer low TDS, but the species tolerates brackish conditions well.',
            optimal:
                'Optimal: 0–500 ppm (freshwater culture)\nTolerable: up to ~10,000 ppm (10 ppt salinity)',
            reference: 'FAO - Cultured Aquatic Species: Oreochromis niloticus',
            link:
                'https://www.fao.org/fishery/en/culturedspecies/oreochromis_niloticus',
          ),
          const SizedBox(height: 24),

          _buildParameterSection(
            context: context,
            title: 'Turbidity (NTU)',
            description:
                'Turbidity affects visibility and gill function in Nile tilapia. Moderate turbidity is tolerable, but low levels support better growth and feeding.',
            optimal:
                'Optimal: <50 NTU (preferably <30 NTU for improved growth and visibility)',
            reference: 'FAO - Improving Pond Water Quality for Fish Culture',
            link:
                'https://www.fao.org/fishery/static/FAO_Training/FAO_Training/General/x6709e/x6709e02.htm',
          ),
          const SizedBox(height: 32),

          const Text(
            'General Tips for Nile Tilapia Farming',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- Use SmartPond to keep parameters in these Nile tilapia-specific ranges → achieve survival rates of 80-95% and growth of 2-4 g/day.\n'
            '- Apply aeration, water exchange, or biofloc to maintain quality.\n'
            '- Always refer to FAO guidelines and local experts for site-specific adjustments tailored to Oreochromis niloticus.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildParameterSection({
    required BuildContext context,
    required String title,
    required String description,
    required String optimal,
    required String reference,
    required String link,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(description, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        Text(
          optimal,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        _buildReferenceLink(context, reference, link),
      ],
    );
  }
}

// Tab 2: App Usage (tidak berubah)
class _AppUsageTab extends StatelessWidget {
  const _AppUsageTab();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'App Usage Manual',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'This section explains how to use the features of the SmartPond application.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          const Text(
            '1. Dashboard',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- View real-time sensor data (air temperature, humidity, water temperature, pH, TDS, turbidity) for your assigned devices.\n'
            '- Select a device from the dropdown to switch views.\n'
            '- Click on alerts or history buttons to navigate to those screens.\n'
            '- The dashboard updates automatically with the latest data.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          const Text(
            '2. Alerts',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- Displays unread and all alerts for your assigned devices.\n'
            '- Unread alerts are marked with a red dot.\n'
            '- Swipe to delete an alert or long-press to enter selection mode for bulk delete.\n'
            '- Alerts are updated in real-time via notifications.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          const Text(
            '3. History',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- View historical sensor data charts for your assigned devices.\n'
            '- Charts include air temperature, humidity, water temperature, pH, TDS, and turbidity.\n'
            '- Use the settings button (gear icon) to select date range, sensors, and export data (CSV, PDF, Excel).\n'
            '- Data is limited to the last 100 entries for performance.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          const Text(
            '4. Maps',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- Displays device locations on a map (using OpenStreetMap).\n'
            '- Markers show active (green) or inactive (red) status.\n'
            '- Tap a marker to view details (device ID, status, last seen, coordinates, photo).\n'
            '- Use the "Active Only" switch to filter markers.\n'
            '- Recentralize the map using the location icon button.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),

          const Text(
            'General Tips',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            '- Ensure notifications are enabled for real-time alerts.\n'
            '- For any issues, contact support or check app updates.\n'
            '- Data is secured and accessible based on your assigned devices.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
