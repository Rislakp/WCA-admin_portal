import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';


class FooterText extends StatelessWidget {
  const FooterText({super.key});

  @override
  Widget build(BuildContext context) {
    const Color textGrey = Color(0xFF667085);

    return Text(
      'Protected by enterprise-grade encryption 🔒',
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: textGrey,
      ),
      textAlign: TextAlign.center,
    );
  }
}
