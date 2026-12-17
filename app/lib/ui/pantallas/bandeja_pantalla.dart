import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../repositorios/actividad_repo.dart';
import '../../repositorios/tipos_repo.dart';
import '../../servicios/bandeja_servicio.dart';
import '../arranque.dart';
import '../formato.dart';
import '../sesion.dart';
import '../tema.dart';
import '../widgets/semaforo_etiqueta.dart';
import 'detalle_pantalla.dart';
import 'radicar_pantalla.dart';

class BandejaPantalla extends StatefulWidget {
  const BandejaPantalla({super.key});

  @override
  State<BandejaPantalla> createState() => _BandejaPantallaState();
}

class _BandejaPantallaState extends State<BandejaPantalla> {
  FiltroRapido _rapido = FiltroRapido.enTramite;
  FiltroBandeja _filtro = const FiltroBandeja();
  final _busqueda = TextEditingController();
  Timer? _espera;
  Bandeja? _bandeja;
  bool _cargando = false;
  Object? _error;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final b = await context.read<Servicios>().bandeja.cargar(_rapido, _filtro);
      if (!mounted || pedido != _pedido) return;
      setState(() => _bandeja = b);
    } catch (e) {
      if (mounted && pedido == _pedido) setState(() => _error = e);
    } finally {
      if (mounted && pedido == _pedido) setState(() => _cargando = false);
    }
  }

  void _alEscribir(String texto) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 300), () => _buscar(texto));
  }

  void _buscar(String texto) {
    _espera?.cancel();
    _filtro = FiltroBandeja(
        texto: texto, desde: _filtro.desde, hasta: _filtro.hasta, tipoId: _filtro.tipoId);
    _cargar();
  }

  void _limpiarFiltros() {
    _busqueda.clear();
    _filtro = const FiltroBandeja();
    _rapido = FiltroRapido.todos;
    _cargar();
  }

  Future<void> _abrir(Widget pantalla) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
    if (mounted) _cargar();
  }

  Future<void> _cerrarSesion() async {
    final servicios = context.read<Servicios>();
    final sesion = context.read<Sesion>();
    try {
      await registrarActividad(servicios.bd,
          usuarioId: sesion.usuario?.id, evento: 'LOGOUT', equipo: servicios.equipo);
    } catch (_) {
      // Cerrar sesión no debe fallar por el registro.
    }
    sesion.cerrar();
  }

  Future<void> _abrirFiltros() async {
    final resultado = await showDialog<FiltroBandeja>(
      context: context,
      builder: (_) => _DialogoFiltros(
          filtro: _filtro, servicios: context.read<Servicios>()),
    );
    if (resultado != null) {
      _filtro = FiltroBandeja(
          texto: _busqueda.text,
          desde: resultado.desde,
          hasta: resultado.hasta,
          tipoId: resultado.tipoId);
      _cargar();
    }
  }

  bool get _hayFiltrosAvanzados =>
      _filtro.desde != null || _filtro.hasta != null || _filtro.tipoId != null;

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<Sesion>().usuario!;
    final tema = Theme.of(context);
    final b = _bandeja;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Control de Correspondencia'),
        actions: [
          Center(
            child: Text('${usuario.nombre} · ${usuario.rol.etiqueta}',
                style: const TextStyle(color: Colors.white)),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: _cerrarSesion,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Bandeja', style: tema.textTheme.headlineSmall),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => _abrir(const RadicarPantalla()),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva radicación'),
                ),
              ],
            ),
            if (b != null && (b.porVencer > 0 || b.vencidas > 0)) ...[
              const SizedBox(height: 16),
              _Aviso(porVencer: b.porVencer, vencidas: b.vencidas),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<FiltroRapido>(
                  segments: [
                    for (final f in FiltroRapido.values)
                      ButtonSegment(value: f, label: Text(f.etiqueta)),
                  ],
                  selected: {_rapido},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) {
                    _rapido = s.first;
                    _cargar();
                  },
                ),
                SizedBox(
                  width: 340,
                  child: TextField(
                    controller: _busqueda,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Buscar',
                      hintText: 'Radicado, remitente o asunto',
                    ),
                    onChanged: _alEscribir,
                    onSubmitted: _buscar,
                  ),
                ),
                Badge(
                  isLabelVisible: _hayFiltrosAvanzados,
                  smallSize: 8,
                  child: OutlinedButton.icon(
                    onPressed: _abrirFiltros,
                    icon: const Icon(Icons.filter_list),
                    label: const Text('Filtros'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Encabezado(),
                    const Divider(height: 1),
                    SizedBox(
                      height: 2,
                      child: _cargando ? const LinearProgressIndicator() : null,
                    ),
                    Expanded(child: _contenido(b)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenido(Bandeja? b) {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No se pudo cargar la bandeja.'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    if (b == null) return const SizedBox.shrink();
    if (b.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 40, color: Colors.black38),
            const SizedBox(height: 8),
            const Text('No hay solicitudes con este filtro.'),
            const SizedBox(height: 12),
            OutlinedButton(
                onPressed: _limpiarFiltros, child: const Text('Limpiar filtros')),
          ],
        ),
      );
    }
    return ListView.separated(
      itemCount: b.items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) => _Fila(
        item: b.items[i],
        alTocar: () => _abrir(DetallePantalla(b.items[i].resumen.id)),
      ),
    );
  }
}

/// Anchos relativos de las columnas de la tabla.
const _flex = [3, 3, 2, 4, 6, 3, 2, 2];

Widget _celda(int columna, Widget hijo) => Expanded(
      flex: _flex[columna],
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8), child: hijo),
    );

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(fontWeight: FontWeight.w600, color: Colors.black54);
    const titulos = [
      'Semáforo', 'N.º radicado', 'Ingreso', 'Remitente', 'Asunto', 'Tipo',
      'Fecha límite', 'Estado',
    ];
    return Container(
      color: ColoresInstitucionales.fondo,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(children: [
        for (var i = 0; i < titulos.length; i++)
          _celda(i, Text(titulos[i], style: estilo)),
      ]),
    );
  }
}

class _Fila extends StatelessWidget {
  final ItemBandeja item;
  final VoidCallback alTocar;
  const _Fila({required this.item, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final r = item.resumen;
    Text texto(String s, {FontWeight? peso}) => Text(s,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: peso));
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(children: [
          _celda(0, Align(
              alignment: Alignment.centerLeft,
              child: SemaforoEtiqueta(item.semaforo))),
          _celda(1, texto(r.radicadoEntrada, peso: FontWeight.w600)),
          _celda(2, texto(fmtFecha(r.fechaIngreso))),
          _celda(3, texto(r.remitenteNombre)),
          _celda(4, Tooltip(message: r.asunto, child: texto(r.asunto))),
          _celda(5, texto(r.tipoNombre)),
          _celda(6, texto(fmtFecha(r.fechaLimite))),
          _celda(7, texto(r.estado.etiqueta)),
        ]),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final int porVencer;
  final int vencidas;
  const _Aviso({required this.porVencer, required this.vencidas});

  @override
  Widget build(BuildContext context) {
    final partes = [
      if (porVencer > 0) '$porVencer por vencer',
      if (vencidas > 0) '$vencidas ${vencidas == 1 ? 'vencida' : 'vencidas'}',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFF9A825)),
      ),
      child: Row(children: [
        const Icon(Icons.warning_amber_rounded, color: Color(0xFFB26A00)),
        const SizedBox(width: 12),
        Text(partes.join(' · '),
            style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _DialogoFiltros extends StatefulWidget {
  final FiltroBandeja filtro;
  final Servicios servicios;
  const _DialogoFiltros({required this.filtro, required this.servicios});

  @override
  State<_DialogoFiltros> createState() => _DialogoFiltrosState();
}

class _DialogoFiltrosState extends State<_DialogoFiltros> {
  late DateTime? _desde = widget.filtro.desde;
  late DateTime? _hasta = widget.filtro.hasta;
  late int? _tipoId = widget.filtro.tipoId;
  List<TipoSolicitud> _tipos = const [];

  @override
  void initState() {
    super.initState();
    tiposActivos(widget.servicios.bd).then((t) {
      if (mounted) setState(() => _tipos = t);
    });
  }

  Future<void> _elegirFechas() async {
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: (_desde != null && _hasta != null)
          ? DateTimeRange(start: _desde!, end: _hasta!)
          : null,
      helpText: 'Fecha de ingreso',
    );
    if (rango != null) {
      setState(() {
        _desde = rango.start;
        _hasta = rango.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textoFechas = _desde == null
        ? 'Cualquier fecha'
        : '${fmtFecha(_desde!)} – ${fmtFecha(_hasta!)}';
    return AlertDialog(
      title: const Text('Filtros'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Fecha de ingreso'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _elegirFechas,
              icon: const Icon(Icons.date_range),
              label: Text(textoFechas),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int?>(
              isExpanded: true,
              initialValue: _tipoId,
              decoration: const InputDecoration(labelText: 'Tipo de solicitud'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos')),
                for (final t in _tipos)
                  DropdownMenuItem(value: t.id, child: Text(t.nombre)),
              ],
              onChanged: (v) => setState(() => _tipoId = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, const FiltroBandeja()),
          child: const Text('Quitar filtros'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context,
              FiltroBandeja(desde: _desde, hasta: _hasta, tipoId: _tipoId)),
          child: const Text('Aplicar filtros'),
        ),
      ],
    );
  }
}
