import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/config.dart';
import '../app/theme.dart';
import '../widgets/common.dart';
import 'chatbot_page.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faq = [
    ('How do I track my order?', 'Open the Orders tab and tap your order. Its status updates live as the restaurant prepares and sends it.'),
    ('Can I cancel my order?', 'Yes — while the order status is "Order placed" you can cancel it from the order page. Once the restaurant starts preparing it, please contact support.'),
    ('How are delivery fees calculated?', 'Each restaurant sets its own delivery fee, shown on its page. If your cart has items from more than one restaurant, each restaurant\'s fee applies. Takeaway and dine-in have no delivery fee.'),
    ('What is the service fee?', 'A flat ${AppConfig.currency} 5 per order that helps us run the platform.'),
    ('How do vouchers work?', 'Enter a code in your cart. The discount is a percentage of your subtotal, may have a minimum order and a maximum discount, and is shown before you pay.'),
    ('Which payment methods are accepted?', 'Cash, or card on delivery/pickup using the rider\'s or restaurant\'s POS machine.'),
    ('How do I change my delivery address?', 'Go to Account → Personal details, or edit it on the checkout screen before placing your order.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          MaxWidth(
            maxWidth: 760,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FadeInUp(
                child: Pressable(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatbotPage())),
                  child: Ink(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(18)),
                    child: const Row(children: [
                      Icon(Icons.smart_toy_rounded, color: Colors.white, size: 36),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Chat with the Tawsila Assistant', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                          Text('Get help choosing a meal or restaurant', style: TextStyle(color: Colors.white70)),
                        ]),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Colors.white),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Frequently asked questions'),
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final q in _faq)
                    ExpansionTile(
                      shape: const Border(),
                      title: Text(q.$1, style: const TextStyle(fontWeight: FontWeight.w600)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedAlignment: Alignment.centerLeft,
                      children: [Text(q.$2, style: const TextStyle(color: AppColors.muted, height: 1.45))],
                    ),
                ]),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Contact us'),
              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: const Column(children: [
                  _ContactTile(icon: Icons.phone_outlined, label: 'Call support', value: AppConfig.supportPhone),
                  Divider(indent: 56),
                  _ContactTile(icon: Icons.email_outlined, label: 'Email', value: AppConfig.supportEmail),
                  Divider(indent: 56),
                  ListTile(
                    leading: Icon(Icons.schedule_rounded),
                    title: Text('Support hours', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('Every day, 10:00 AM – 2:00 AM'),
                  ),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _ContactTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(value),
        trailing: IconButton(
          tooltip: 'Copy',
          icon: const Icon(Icons.copy_rounded, size: 20),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            showAppSnack(context, '$value copied');
          },
        ),
      );
}
