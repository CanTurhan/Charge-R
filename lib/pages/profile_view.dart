import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../data/vehicle_data.dart';
import '../models/vehicle_model.dart';
import '../models/user_vehicle_profile.dart';
import '../services/user_preferences.dart';
import '../services/vehicle_profile_repository.dart';
import '../services/account_service.dart';
import 'settings_view.dart';
import '../l10n/app_localizations.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  String? selectedBrand;
  String? selectedModel;
  VehicleModel? selectedVehicle;

  int? selectedYear;
  final kmController = TextEditingController();

  UserVehicleProfile? previewProfile;
  final int currentYear = DateTime.now().year;
  int _profileRevision = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    UserPreferences.changes.addListener(_profileChanged);
    _loadProfile();
  }

  @override
  void dispose() {
    _profileRevision++;
    UserPreferences.changes.removeListener(_profileChanged);
    kmController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final revision = ++_profileRevision;
    final saved = await VehicleProfileRepository.load();
    if (!mounted || revision != _profileRevision || saved == null) return;

    setState(() {
      selectedBrand = saved.vehicle.brand;
      selectedModel = saved.vehicle.model;
      selectedVehicle = saved.vehicle;
      selectedYear = saved.vehicleYear;
      kmController.text = saved.mileageKm.toString();
      previewProfile = saved;
    });
  }

  void _profileChanged() {
    if (!mounted) return;
    setState(() {
      selectedBrand = null;
      selectedModel = null;
      selectedVehicle = null;
      selectedYear = null;
      previewProfile = null;
      kmController.clear();
    });
    _loadProfile();
  }

  Future<void> _saveProfile() async {
    final vehicle = selectedVehicle, year = selectedYear;
    final km = int.tryParse(kmController.text);
    if (_saving || vehicle == null || year == null || km == null) return;
    final uid = AccountService.user?.uid;
    setState(() => _saving = true);
    try {
      await VehicleProfileRepository.save(vehicle: vehicle, year: year, km: km);
      if (!mounted || AccountService.user?.uid != uid) return;
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('Vehicle profile saved'))),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.t(
                'Vehicle profile could not be saved. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.t('Vehicle Profile'),
                    style: AppTextStyles.headline,
                  ),
                ),
                IconButton.filledTonal(
                  key: const Key('profile-settings'),
                  tooltip: context.t('Settings'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsView()),
                  ),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 24),

            DropdownButtonFormField<String>(
              key: ValueKey('brand:$selectedBrand'),
              initialValue: selectedBrand,
              hint: Text(context.t("Brand")),
              items: VehicleData.brands
                  .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                  .toList(),
              onChanged: (v) {
                setState(() {
                  selectedBrand = v;
                  selectedModel = null;
                  selectedVehicle = null;
                  previewProfile = null;
                });
              },
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              key: ValueKey('model:$selectedBrand:$selectedModel'),
              initialValue: selectedModel,
              hint: Text(context.t("Model")),
              items: selectedBrand == null
                  ? []
                  : VehicleData.modelsByBrand(selectedBrand!)
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
              onChanged: (v) {
                setState(() {
                  selectedModel = v;
                  selectedVehicle = null;
                  previewProfile = null;
                });
              },
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<VehicleModel>(
              key: ValueKey(
                'version:$selectedBrand:$selectedModel:${selectedVehicle?.version}',
              ),
              initialValue: selectedVehicle,
              hint: Text(context.t("Version")),
              items: (selectedBrand == null || selectedModel == null)
                  ? []
                  : VehicleData.versions(
                          brand: selectedBrand!,
                          model: selectedModel!,
                        )
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(v.version),
                          ),
                        )
                        .toList(),
              onChanged: (v) {
                setState(() {
                  selectedVehicle = v;
                  _updatePreview();
                });
              },
            ),
            const SizedBox(height: 16),

            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _openYearPicker();
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: context.t("Vehicle year"),
                  suffixIcon: Icon(Icons.keyboard_arrow_down),
                ),
                child: Text(
                  selectedYear?.toString() ?? context.t("Select year"),
                  style: AppTextStyles.body,
                ),
              ),
            ),
            const SizedBox(height: 12),

            TextField(
              controller: kmController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: context.t("Mileage (km)")),
              onChanged: (_) => _updatePreview(),
              onSubmitted: (_) {
                FocusScope.of(context).unfocus();
              },
            ),
            const SizedBox(height: 24),

            if (previewProfile != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  context.t('Estimated battery health: {health}%', {
                    'health': previewProfile!.batteryHealthPercent
                        .toStringAsFixed(0),
                  }),
                  style: AppTextStyles.title,
                ),
              ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed:
                  _saving ||
                      selectedVehicle == null ||
                      selectedYear == null ||
                      kmController.text.isEmpty
                  ? null
                  : _saveProfile,
              child: Text(_saving ? context.t('Saving…') : context.t('Save')),
            ),
          ],
        ),
      ),
    );
  }

  void _updatePreview() {
    final km = int.tryParse(kmController.text);
    if (selectedVehicle == null || selectedYear == null || km == null) {
      setState(() => previewProfile = null);
      return;
    }

    setState(() {
      previewProfile = UserVehicleProfile(
        vehicle: selectedVehicle!,
        vehicleYear: selectedYear!,
        mileageKm: km,
      );
    });
  }

  void _openYearPicker() {
    final years = List.generate(currentYear - 1980 + 1, (i) => currentYear - i);

    int tempIndex = selectedYear == null ? 0 : years.indexOf(selectedYear!);
    if (tempIndex < 0) tempIndex = 0;

    int tempSelectedYear = years[tempIndex];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (_) {
        return SizedBox(
          height: 350,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(context.t("Select Year"), style: AppTextStyles.title),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          selectedYear = tempSelectedYear;
                        });

                        _updatePreview();
                        Navigator.pop(context);
                      },
                      child: Text(context.t("Done")),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoPicker(
                  itemExtent: 40,
                  scrollController: FixedExtentScrollController(
                    initialItem: tempIndex,
                  ),
                  onSelectedItemChanged: (i) {
                    HapticFeedback.selectionClick();
                    tempSelectedYear = years[i];
                  },
                  children: List.generate(years.length, (i) {
                    return Center(
                      child: Text(
                        years[i].toString(),
                        style: AppTextStyles.body.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
