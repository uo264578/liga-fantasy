import 'package:material_ui/material_ui.dart';

import '../estado/partida.dart';
import '../main.dart';

/// Crear cuenta o entrar con correo y contraseña. Con la cuenta, si cambias
/// de móvil o de navegador, recuperas tu liga.
class CajaCuenta extends StatefulWidget {
  const CajaCuenta(this.partida, {super.key, this.alEntrar});
  final Partida partida;
  final VoidCallback? alEntrar;

  @override
  State<CajaCuenta> createState() => _CajaCuentaState();
}

class _CajaCuentaState extends State<CajaCuenta> {
  final correo = TextEditingController();
  final contrasena = TextEditingController();
  bool tengoCuenta = false;
  bool ver = false;
  String? error;
  String? aviso;

  @override
  void dispose() {
    correo.dispose();
    contrasena.dispose();
    super.dispose();
  }

  Future<void> _hacer(Future<void> Function() f, {String? ok}) async {
    setState(() {
      error = null;
      aviso = null;
    });
    try {
      await f();
      if (!mounted) return;
      setState(() => aviso = ok);
      if (ok == null) widget.alEntrar?.call();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        if (p.conCuenta) {
          return Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(color: colorPanel, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.account_circle, color: colorOro),
              const SizedBox(width: 8),
              Expanded(child: Text(p.correo!, overflow: TextOverflow.ellipsis)),
              TextButton(onPressed: p.sincronizando ? null : () => _cerrar(context), child: const Text('Cerrar sesión')),
            ]),
          );
        }
        final ocupado = p.sincronizando;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: colorPanel, borderRadius: BorderRadius.circular(14), border: Border.all(color: colorOro)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Icon(Icons.account_circle, color: colorOro),
              const SizedBox(width: 8),
              Text(tengoCuenta ? 'Entrar con tu cuenta' : 'Crea tu cuenta',
                  style: titulo.copyWith(fontSize: 20, color: colorOro)),
            ]),
            const SizedBox(height: 6),
            Text(
              tengoCuenta
                  ? 'Entra con tu correo y recuperas tu liga, también desde otro móvil o navegador.'
                  : 'Con tu correo y una contraseña. Así, si cambias de móvil o de navegador, recuperas tu liga.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: correo,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Correo', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contrasena,
              obscureText: !ver,
              autocorrect: false,
              autofillHints: [tengoCuenta ? AutofillHints.password : AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: tengoCuenta ? 'Contraseña' : 'Contraseña (mínimo 6 caracteres)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: ver ? 'Ocultar' : 'Ver',
                  icon: Icon(ver ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => ver = !ver),
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!, style: const TextStyle(color: colorRojo)),
              ),
            if (aviso != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(aviso!, style: const TextStyle(color: colorVerde)),
              ),
            if (ocupado) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: ocupado
                  ? null
                  : () => _hacer(() => tengoCuenta
                      ? p.iniciarSesion(correo.text, contrasena.text)
                      : p.registrarse(correo.text, contrasena.text)),
              child: Text(tengoCuenta ? 'Entrar' : 'Crear cuenta'),
            ),
            TextButton(
              onPressed: ocupado
                  ? null
                  : () => setState(() {
                        tengoCuenta = !tengoCuenta;
                        error = aviso = null;
                      }),
              child: Text(tengoCuenta ? 'No tengo cuenta: crear una' : 'Ya tengo cuenta'),
            ),
            if (tengoCuenta)
              TextButton(
                onPressed: ocupado
                    ? null
                    : () {
                        if (correo.text.trim().isEmpty) {
                          setState(() => error = 'Escribe tu correo y vuelve a pulsar.');
                          return;
                        }
                        _hacer(() => p.recuperarContrasena(correo.text),
                            ok: 'Te hemos mandado un correo para poner una contraseña nueva '
                                '(mira también en spam).');
                      },
                child: const Text('He olvidado la contraseña', style: TextStyle(color: Colors.white54)),
              ),
          ]),
        );
      },
    );
  }

  void _cerrar(BuildContext context) {
    final p = widget.partida;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: Text(p.esOnline
            ? 'Dejarás de ver tu liga en este móvil. Vuelve a entrar con tu correo para recuperarla.'
            : 'Puedes volver a entrar cuando quieras con tu correo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              p.cerrarSesion();
            },
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}

/// Pantalla solo con la cuenta (para quien ya está en una liga sin cuenta).
class PantallaCuenta extends StatelessWidget {
  const PantallaCuenta(this.partida, {super.key});
  final Partida partida;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tu cuenta')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          CajaCuenta(partida, alEntrar: () => Navigator.of(context).maybePop()),
        ]),
      );
}
