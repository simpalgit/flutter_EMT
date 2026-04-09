import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';

class DashboardStatsWidget extends StatelessWidget {
  final HomeController controller;

  const DashboardStatsWidget({Key? key, required this.controller})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final dashboard = controller.homeCount.value;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard Statistics',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Main Stats Row
            Row(
              children: [
                // Total Tires
                _buildStatCard(
                  title: 'Total Tires',
                  value: dashboard?.totalTiresCount?.toString() ?? '0',
                  icon: Icons.tire_repair,
                  color: Colors.red,
                ),
                const SizedBox(width: 12),

                // Total Vehicles
                _buildStatCard(
                  title: 'Total Vehicles',
                  value: dashboard?.vehicleCount?.toString() ?? '0',
                  icon: Icons.directions_car,
                  color: Colors.blue,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Secondary Stats Row
            Row(
              children: [
                // Tires in Service
                _buildStatCard(
                  title: 'In Service',
                  value: dashboard?.tiresInServiceCount?.toString() ?? '0',
                  icon: Icons.build,
                  color: Colors.green,
                ),
                const SizedBox(width: 12),

                // Tires in Inventory
                _buildStatCard(
                  title: 'In Inventory',
                  value: dashboard?.tiresInInventoryCount?.toString() ?? '0',
                  icon: Icons.inventory,
                  color: Colors.orange,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Additional Stats Row
            Row(
              children: [
                // Scrap Tires
                _buildStatCard(
                  title: 'Scrap',
                  value: dashboard?.scrapTireCount?.toString() ?? '0',
                  icon: Icons.delete,
                  color: Colors.grey,
                ),
                const SizedBox(width: 12),

                // Low Inflation
                _buildStatCard(
                  title: 'Low Inflation',
                  value: dashboard?.tiresBelowInflationCount?.toString() ?? '0',
                  icon: Icons.warning,
                  color: Colors.yellow,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Last Stats Row
            Row(
              children: [
                // Low Tread Depth
                _buildStatCard(
                  title: 'Low Tread',
                  value:
                      dashboard?.tiresWithLowTreadDepthCount?.toString() ?? '0',
                  icon: Icons.trending_down,
                  color: Colors.purple,
                ),
                const SizedBox(width: 12),

                // Rim Count
                _buildStatCard(
                  title: 'Rims',
                  value: dashboard?.rimCount?.toString() ?? '0',
                  icon: Icons.circle,
                  color: Colors.cyan,
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
