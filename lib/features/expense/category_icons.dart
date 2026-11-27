import 'package:material_ui/material_ui.dart';

import '../../design/icons.dart';

/// Maps a category ID to its Phosphor icon for the Harcama gir form.
IconData categoryIcon(String categoryId) {
  return switch (categoryId) {
    'cat_exp_market' => Ph.shoppingCart,
    'cat_exp_housing' => Ph.house,
    'cat_exp_bills' => Ph.receipt,
    'cat_exp_dining' => Ph.forkKnife,
    'cat_exp_transport' => Ph.bus,
    'cat_exp_shopping' => Ph.tag,
    'cat_exp_health' => Ph.heart,
    'cat_exp_interest' => Ph.creditCard,
    'cat_exp_other' => Ph.dotsThree,
    _ => Ph.tag,
  };
}
