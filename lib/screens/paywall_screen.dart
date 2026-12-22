import 'package:flutter/material.dart';
import '../main.dart';
import '../widgets/crown_mark.dart';

enum SubscriptionPlan { weekly, monthly, yearly }

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  SubscriptionPlan selectedPlan = SubscriptionPlan.monthly;

  // UI demo only. Real purchase verification is not connected yet.
  String subscriptionStatus = 'Free';

  String get selectedPlanName {
    switch (selectedPlan) {
      case SubscriptionPlan.weekly:
        return 'Weekly';
      case SubscriptionPlan.monthly:
        return 'Monthly';
      case SubscriptionPlan.yearly:
        return 'Yearly';
    }
  }

  void _showPaymentMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Google Play payment is not connected yet. '
          'Real subscription will be available after billing integration.',
        ),
      ),
    );
  }

  void _unlockPremium() {
    _showPaymentMessage();
  }

  void _subscribe() {
    _showPaymentMessage();
  }

  Widget _planCard({
    required SubscriptionPlan plan,
    required String title,
    required String price,
    required String duration,
    String? badge,
  }) {
    final selected = selectedPlan == plan;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        setState(() {
          selectedPlan = plan;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : AppColors.muted.withValues(alpha: .3),
            width: selected ? 2 : 1,
          ),
          color: selected
              ? AppColors.primary.withValues(alpha: .08)
              : Theme.of(context).colorScheme.surface,
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    duration,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              price,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Distance Premium'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF101B3C),
                      Color(0xFF30205E),
                      Color(0xFF7547A8),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF5B45A0).withValues(alpha: .22),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      width: 112,
                      height: 100,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .10),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFFFD778).withValues(alpha: .55),
                        ),
                      ),
                      child: const Center(child: CrownMark(size: 65)),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'GO PREMIUM',
                      style: TextStyle(
                        color: Color(0xFFFFD778),
                        letterSpacing: 3,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Make every journey\ncount even more.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Unlock the full Smart Distance experience.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, height: 1.4),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Premium benefits',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              const _BenefitTile(
                icon: Icons.insights_rounded,
                title: 'Advanced journey insights',
                subtitle: 'More detailed travel statistics and summaries.',
              ),
              const _BenefitTile(
                icon: Icons.map_rounded,
                title: 'Enhanced route experience',
                subtitle: 'Extra route tools as they become available.',
              ),
              const _BenefitTile(
                icon: Icons.history_rounded,
                title: 'Journey organization',
                subtitle: 'Helpful tools to review and manage your trips.',
              ),

              const SizedBox(height: 20),

              // SUBSCRIPTION STATUS
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your current status',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      subscriptionStatus,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Choose your package',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 13),

              _planCard(
                plan: SubscriptionPlan.weekly,
                title: 'Weekly',
                price: 'Price TBD',
                duration: '7 days subscription',
              ),

              _planCard(
                plan: SubscriptionPlan.monthly,
                title: 'Monthly',
                price: 'Price TBD',
                duration: '1 month subscription',
                badge: 'POPULAR',
              ),

              _planCard(
                plan: SubscriptionPlan.yearly,
                title: 'Yearly',
                price: 'Price TBD',
                duration: '1 year subscription',
                badge: 'BEST VALUE',
              ),

              const SizedBox(height: 12),

              // UNLOCK BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _unlockPremium,
                  icon: const CrownMark(size: 19),
                  label: const Text(
                    'UNLOCK PREMIUM',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // SUBSCRIBE BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: _subscribe,
                  child: Text(
                    'SUBSCRIBE - $selectedPlanName',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              TextButton(
                onPressed: _showPaymentMessage,
                child: const Text('Restore Purchases'),
              ),

              Text(
                'Selected: $selectedPlanName. Actual prices and billing '
                'will be provided by Google Play after payment integration.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? AppColors.muted : Colors.black45,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 12),

              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Maybe later'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.check_circle_rounded, color: AppColors.green),
        ],
      ),
    );
  }
}
