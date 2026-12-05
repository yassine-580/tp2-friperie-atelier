import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'photo.dart';
import 'pick_image_stub.dart'
    if (dart.library.js_interop) 'pick_image_web.dart';
import 'store.dart';
import 'ui_components.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final Future<Json> _profile;

  @override
  void initState() {
    super.initState();
    _profile = context.read<StoreSession>().api.profile();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Json>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return StatusPane(
            snapshotError(snapshot),
            icon: Icons.cloud_off_outlined,
          );
        }
        return _ProfileForm(profile: snapshot.requireData);
      },
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.profile});
  final Json profile;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  late final _birthday = TextEditingController(
    text: widget.profile['birthday'] as String,
  );
  late final _address = TextEditingController(
    text: widget.profile['address'] as String,
  );
  late final _postalCode = TextEditingController(
    text: widget.profile['postalCode'] as String,
  );
  late final _city = TextEditingController(
    text: widget.profile['city'] as String,
  );
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _birthday.dispose();
    _address.dispose();
    _postalCode.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_birthday.text) ?? DateTime(now.year - 20),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Anniversaire',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (selected != null && mounted) {
      _birthday.text = selected.toIso8601String().substring(0, 10);
    }
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<StoreSession>().api.saveProfile({
        'password': _password.text,
        'birthday': _birthday.text,
        'address': _address.text,
        'postalCode': _postalCode.text,
        'city': _city.text,
      });
      if (mounted) {
        _password.clear();
        showMessage(context, 'Profil enregistré.');
      }
    } on StoreException catch (error) {
      if (mounted) showMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    await context.read<StoreSession>().logout();
  }

  @override
  Widget build(BuildContext context) {
    return Pane(
      width: 620,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            const Heading('Mon profil'),
            gap,
            TextFormField(
              initialValue: widget.profile['login'] as String,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Login',
                suffixIcon: Icon(Icons.lock_outline),
              ),
            ),
            gap,
            TextFormField(
              controller: _password,
              enabled: !_busy,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'Password',
                hintText: '••••••••',
                helperText: 'Laissez vide pour conserver votre mot de passe.',
              ),
              validator: (value) =>
                  value!.isNotEmpty && (value.length < 8 || value.length > 128)
                  ? 'Utilisez entre 8 et 128 caractères.'
                  : null,
            ),
            gap,
            TextFormField(
              controller: _birthday,
              enabled: !_busy,
              readOnly: true,
              onTap: _pickBirthday,
              decoration: const InputDecoration(
                labelText: 'Anniversaire',
                hintText: 'AAAA-MM-JJ',
                suffixIcon: Icon(Icons.calendar_today_outlined),
              ),
            ),
            gap,
            TextFormField(
              controller: _address,
              enabled: !_busy,
              maxLength: 180,
              decoration: const InputDecoration(
                labelText: 'Adresse',
                counterText: '',
              ),
            ),
            gap,
            TextFormField(
              controller: _postalCode,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Code postal',
                counterText: '',
              ),
            ),
            gap,
            TextFormField(
              controller: _city,
              enabled: !_busy,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Ville',
                counterText: '',
              ),
            ),
            gap,
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Valider'),
            ),
            TextButton(
              onPressed: _busy ? null : _logout,
              child: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
    );
  }
}

class PublishPage extends StatefulWidget {
  const PublishPage({super.key});

  @override
  State<PublishPage> createState() => _PublishPageState();
}

class _PublishPageState extends State<PublishPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _category = TextEditingController();
  final _size = TextEditingController();
  final _brand = TextEditingController();
  final _price = TextEditingController();
  ({Uint8List preview, String sample})? _photo;
  bool _classifying = false;
  bool _saving = false;
  String? _error;

  bool get _busy => _classifying || _saving;

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _size.dispose();
    _brand.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _selectPhoto() async {
    final api = context.read<StoreSession>().api;
    setState(() {
      _classifying = true;
      _error = null;
    });
    try {
      final chosen = await chooseImage();
      if (chosen == null || !mounted) return;
      setState(() {
        _photo = null;
        _category.clear();
      });
      if (chosen.length > 12 * 1024 * 1024) {
        throw const FormatException('Choisissez une image de 12 Mo maximum.');
      }
      final photo = await preparePhoto(chosen);
      if (!mounted) return;
      final category = await api.classify(photo.sample);
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _category.text = category;
      });
    } on StoreException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Impossible de lire cette image.');
    } finally {
      if (mounted) setState(() => _classifying = false);
    }
  }

  String? _required(String? value) =>
      value!.trim().isEmpty ? 'Complétez ce champ.' : null;

  Future<void> _publish() async {
    if (_busy) return;
    final valid = _form.currentState!.validate();
    final photo = _photo;
    if (photo == null) {
      setState(
        () => _error ??= 'Choisissez une image pour déterminer la catégorie.',
      );
    }
    if (!valid || photo == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<StoreSession>().api.publish({
        'title': _title.text,
        'size': _size.text,
        'brand': _brand.text,
        'price': int.parse(_price.text),
        'image': base64Encode(photo.preview),
        'sample': photo.sample,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on StoreException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter un vêtement')),
      body: SafeArea(
        child: Pane(
          width: 620,
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                if (_photo case final photo?)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(
                      photo.preview,
                      fit: BoxFit.contain,
                      height: 210,
                      semanticLabel: 'Aperçu du vêtement',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _selectPhoto,
                  icon: const Icon(Icons.upload_outlined),
                  label: Text(
                    _classifying ? 'Analyse en cours…' : 'Choisir une image',
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Utilisez une photo de face, avec un seul vêtement sur fond uni.',
                ),
                gap,
                TextFormField(
                  controller: _title,
                  maxLength: 100,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Titre',
                    counterText: '',
                  ),
                  validator: _required,
                ),
                gap,
                TextFormField(
                  controller: _category,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Catégorie',
                    hintText: 'Détectée à partir de l’image',
                    suffixIcon: Icon(Icons.auto_awesome_outlined),
                  ),
                ),
                gap,
                TextFormField(
                  controller: _size,
                  maxLength: 30,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Taille',
                    counterText: '',
                  ),
                  validator: _required,
                ),
                gap,
                TextFormField(
                  controller: _brand,
                  maxLength: 80,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Marque',
                    counterText: '',
                  ),
                  validator: _required,
                ),
                gap,
                TextFormField(
                  controller: _price,
                  enabled: !_busy,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Prix (DH)',
                    counterText: '',
                  ),
                  validator: (value) => (int.tryParse(value ?? '') ?? 0) <= 0
                      ? 'Saisissez un prix entier supérieur à zéro.'
                      : null,
                ),
                if (_error case final error?) ...[
                  gap,
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
                gap,
                FilledButton(
                  onPressed: _busy ? null : _publish,
                  child: Text(_saving ? 'Enregistrement…' : 'Valider'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
