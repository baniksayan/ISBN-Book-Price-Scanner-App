import 'package:book_store/data/repositories/user_repository.dart';
import 'package:book_store/data/services/user_preferences_service.dart';
import 'package:book_store/ui/features/onboarding/view_models/loading_splash_view_model.dart';
import 'package:book_store/ui/features/onboarding/view_models/name_login_view_model.dart';
import 'package:book_store/ui/features/onboarding/view_models/splash_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserRepository', () {
    test(
      'returns null when no name is stored or stored value is blank',
      () async {
        final repoEmpty = UserRepository(
          preferencesService: InMemoryUserPreferencesService(),
        );
        expect(await repoEmpty.getSavedUserName(), isNull);

        final repoBlank = UserRepository(
          preferencesService: InMemoryUserPreferencesService(
            initialUserName: '   ',
          ),
        );
        expect(await repoBlank.getSavedUserName(), isNull);
      },
    );

    test('trims and saves valid user name', () async {
      final service = InMemoryUserPreferencesService();
      final repo = UserRepository(preferencesService: service);

      final saved = await repo.saveUserName('  Sayan  ');
      expect(saved, 'Sayan');
      expect(await repo.getSavedUserName(), 'Sayan');
    });

    test('throws ArgumentError when saving blank name', () async {
      final repo = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );

      expect(() => repo.saveUserName('   '), throwsArgumentError);
    });
  });

  group('SplashViewModel', () {
    test('routes to login when user name is not saved', () async {
      final repo = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );
      final vm = SplashViewModel(
        userRepository: repo,
        splashDuration: Duration.zero,
      );

      await vm.initialize();

      expect(vm.destination, SplashDestination.login);
      expect(vm.savedUserName, isNull);
    });

    test('routes to loading when user name is already saved', () async {
      final repo = UserRepository(
        preferencesService: InMemoryUserPreferencesService(
          initialUserName: 'Sayan',
        ),
      );
      final vm = SplashViewModel(
        userRepository: repo,
        splashDuration: Duration.zero,
      );

      await vm.initialize();

      expect(vm.destination, SplashDestination.loading);
      expect(vm.savedUserName, 'Sayan');
    });
  });

  group('NameLoginViewModel', () {
    test('sets validationError when name is empty', () async {
      final repo = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );
      final vm = NameLoginViewModel(userRepository: repo);

      final result = await vm.submitName('   ');

      expect(result, isNull);
      expect(vm.validationError, isNotNull);

      vm.clearValidationError();
      expect(vm.validationError, isNull);
    });

    test('saves valid name and returns normalized string', () async {
      final repo = UserRepository(
        preferencesService: InMemoryUserPreferencesService(),
      );
      final vm = NameLoginViewModel(userRepository: repo);

      final result = await vm.submitName('  Ananya  ');

      expect(result, 'Ananya');
      expect(vm.validationError, isNull);
      expect(await repo.getSavedUserName(), 'Ananya');
    });
  });

  group('LoadingSplashViewModel', () {
    test('formats greeting and becomes ready after loadingDuration', () async {
      final firstTimeVm = LoadingSplashViewModel(
        userName: 'Sayan',
        isReturningUser: false,
        loadingDuration: Duration.zero,
      );
      expect(firstTimeVm.greetingText, 'Welcome, Sayan');
      await firstTimeVm.startLoading();
      expect(firstTimeVm.isReady, isTrue);

      final returningVm = LoadingSplashViewModel(
        userName: 'Sayan',
        isReturningUser: true,
        loadingDuration: Duration.zero,
      );
      expect(returningVm.greetingText, 'Welcome back, Sayan');
      await returningVm.startLoading();
      expect(returningVm.isReady, isTrue);
    });
  });
}
