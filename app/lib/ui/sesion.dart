import 'package:material_ui/material_ui.dart';

import '../dominio/modelos.dart';

/// Usuario que inició sesión.
class Sesion extends ChangeNotifier {
  Usuario? _usuario;
  Usuario? get usuario => _usuario;

  void iniciar(Usuario u) {
    _usuario = u;
    notifyListeners();
  }

  void cerrar() {
    _usuario = null;
    notifyListeners();
  }
}
