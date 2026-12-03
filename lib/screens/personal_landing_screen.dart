import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../theme/calendar_theme.dart';
import '../widgets/side_menu.dart';
import 'calendar_screen.dart';

const _ink = Color(0xFF1B2330);
const _muted = Color(0xFF5C6770);
const _teal = Color(0xFF2BBFB8);
const _tealDeep = Color(0xFF149A94);
const _mint = Color(0xFFF3F7F6);

/// First screen of Personal Stock Calendar, before the calendar itself.
class PersonalLandingScreen extends StatefulWidget {
  const PersonalLandingScreen({super.key});

  @override
  State<PersonalLandingScreen> createState() => _PersonalLandingScreenState();
}

class _PersonalLandingScreenState extends State<PersonalLandingScreen> {
  String? _boundUid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthController>();
    final uid = auth.uid;
    if (uid == null || uid == _boundUid) return;
    _boundUid = uid;
    final firebase = auth.firebaseActive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CalendarController>().bind(uid: uid, firebase: firebase);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Theme(
      data: buildLightTheme(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: _mint,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: _mint,
          drawer: SideMenu(
            email: auth.email ?? '',
            onImport: () => importPersonalBuys(context),
            onExport: () => exportPersonalBuys(context),
            onReset: () => confirmResetPersonalCalendar(context),
            onSelectView: (view) => openPersonalCalendar(context, view),
          ),
          body: const Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _LandingPainter())),
              SafeArea(child: _LandingBody()),
            ],
          ),
        ),
      ),
    );
  }
}

void openPersonalCalendar(BuildContext context, CalendarView view) {
  context.read<CalendarController>().show(view);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/calendar'),
      builder: (_) => const CalendarScreen(),
    ),
  );
}

class _LandingBody extends StatelessWidget {
  const _LandingBody();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            tooltip: 'Menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu, color: _ink),
          ),
        ),
        const _BrandMark(),
        const Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(28, 12, 28, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Headline(),
                  SizedBox(height: 18),
                  Text(
                    'Keep track of all our investments at one place.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 15, height: 1.45),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Learn the unit purchase performance of your portfolio by clicking on dashboard.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 15, height: 1.45),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'This tool facilitates transparency and sharing of stock portfolio details with peers and friends.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 15, height: 1.45),
                  ),
                  SizedBox(height: 28),
                  _LandingActions(),
                  SizedBox(height: 28),
                  _Motif(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _importPortfolio(BuildContext context) {
  return importPersonalBuys(context);
}

class _LandingActions extends StatelessWidget {
  const _LandingActions();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LandingButton(
          label: 'My Personal Calendar',
          filled: true,
          onPressed: () => openPersonalCalendar(context, CalendarView.month),
        ),
        const SizedBox(height: 12),
        _LandingButton(
          label: 'Import Portfolio',
          filled: false,
          onPressed: () => _importPortfolio(context),
        ),
      ],
    );
  }
}

class _LandingButton extends StatelessWidget {
  const _LandingButton({
    required this.label,
    required this.filled,
    required this.onPressed,
  });

  final String label;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: filled
          ? FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _tealDeep,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onPressed,
              child: Text(label),
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _ink,
                side: const BorderSide(color: Color(0xFFE4E7EB)),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onPressed,
              child: Text(label),
            ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Personal Stock Calendar',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ink,
              fontSize: 34,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
            ),
          ),
        ),
        Text(
          'for InvestorsZ',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _teal,
            fontSize: 34,
            height: 1.08,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
      ],
    );
  }
}

class _Motif extends StatelessWidget {
  const _Motif();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ShapeCard(
          color: Color(0xFFE7F4F1),
          child: Icon(Icons.savings_outlined, color: _tealDeep, size: 28),
        ),
        SizedBox(width: 14),
        _RoundIcon(icon: Icons.bar_chart),
        SizedBox(width: 14),
        _ShapeCard(
          color: Colors.white,
          child: Icon(Icons.groups_outlined, color: _tealDeep, size: 28),
        ),
      ],
    );
  }
}

class _ShapeCard extends StatelessWidget {
  const _ShapeCard({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F1C28),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x140F1C28),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Icon(icon, color: _tealDeep, size: 34),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140F1C28),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_month, color: _tealDeep, size: 20),
            SizedBox(width: 8),
            Text(
              'Stock Calendar AI',
              style: TextStyle(
                color: _ink,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LandingPainter extends CustomPainter {
  const _LandingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..style = PaintingStyle.fill;
    fill.color = const Color(0x332BBFB8);
    canvas.drawCircle(Offset(size.width + 10, 80), 120, fill);
    fill.color = const Color(0x22149A94);
    canvas.drawCircle(Offset(-20, size.height * 0.72), 90, fill);
    fill.color = const Color(0x66FFFFFF);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width - 130, size.height * 0.58, 160, 180),
        const Radius.circular(40),
      ),
      fill,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFD5E4E0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-40, 120, 150, 190),
        const Radius.circular(36),
      ),
      stroke,
    );
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.28),
      46,
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
