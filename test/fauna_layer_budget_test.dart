import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisinos_usp_app/controllers/living_clue/environmental_layers_controller.dart';
import 'package:unisinos_usp_app/controllers/living_clue/living_clue_map_controller.dart';
import 'package:unisinos_usp_app/models/environmental_layer_model.dart';
import 'package:unisinos_usp_app/screens/living_clue/living_clue_map_screen.dart';
import 'package:unisinos_usp_app/services/ai_assistant_context_service.dart';
import 'rieonlife/space_map_test.dart' show MapData, MapLayers, MapUser;
import 'rieonlife/location_picker_test.dart' show OfflineTiles;
import 'rieonlife/fauna_test.dart' show FaunaFake, faunaResult;
import 'package:unisinos_usp_app/controllers/auth/user_controller.dart';
import 'package:unisinos_usp_app/services/auth_user.dart';
import 'package:unisinos_usp_app/services/locker_service.dart';

void main() {
  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'third fauna layer sends no request until a slot is released at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        Get.testMode = true;
        SharedPreferences.setMockInitialValues({
          'living_clue_map_tutorial_seen': true,
          'atopos_map_tutorial_v1': true,
        });
        Get.put(AiAssistantContextService());
        Get.put<UserController>(MapUser()).user.value = const AuthUser(
          id: 1,
          name: 'Teste',
          email: 'test@example.com',
          token: 'test',
          profile: 10,
          usageMode: 'inventor',
        );
        Get.put(LockerService());
        Get.put<LivingClueMapController>(MapData());
        final c = Get.put<EnvironmentalLayersController>(MapLayers());

        c.layers.addAll([
          for (final id in ['hydrography', 'population-density'])
            EnvironmentalLayerModel.fromJson({
              'id': id,
              'name': id,
              'available': true,
              'min_zoom': 10,
              'max_zoom': 18,
              'tile_url': '/api/environmental_tiles/$id/{z}/{x}/{y}.png',
            }),
        ]);
        await c.toggle('hydrography', true);
        await c.toggle('population-density', true);
        final source = FaunaFake();
        await tester.pumpWidget(
          GetMaterialApp(
            home: LivingClueMapScreen(
              tileProvider: OfflineTiles(),
              faunaSource: source,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Camadas ambientais'));
        await tester.pumpAndSettle();
        final toggle = find.descendant(
          of: find.widgetWithText(
            SwitchListTile,
            'Fauna observada · iNaturalist',
          ),
          matching: find.byType(Switch),
        );
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(source.mapResponses, isEmpty);
        expect(c.selectedCount, 2);
        expect(
          find.text(EnvironmentalLayersController.limitMessage),
          findsWidgets,
        );
        await c.toggle('hydrography', false);
        await tester.pumpAndSettle();
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump(const Duration(milliseconds: 1));
        expect(source.mapResponses, hasLength(1));
        expect(c.selectedCount, 2);
        source.mapResponses.single.complete(faunaResult(1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
      },
    );
  }
}
