import 'package:flutter/material.dart';

AnimationStyle fastAnimation(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 110),
        reverseDuration: Duration(milliseconds: 80),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
