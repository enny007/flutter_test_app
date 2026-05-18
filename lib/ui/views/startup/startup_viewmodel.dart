import 'package:stacked/stacked.dart';
import 'package:flutter_test_app/app/app.locator.dart';
import 'package:flutter_test_app/app/app.router.dart';
import 'package:stacked_services/stacked_services.dart';

class StartupViewModel extends BaseViewModel {
  final _navigationService = locator<NavigationService>();

  // A brief splash so the cycling faces are visible before the home view
  // takes over. Keep this short on web — a long static splash feels broken.
  Future runStartupLogic() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    _navigationService.replaceWithHomeView();
  }
}
