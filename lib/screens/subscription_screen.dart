import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/equilibra_mark.dart';

class SubscriptionScreen extends StatefulWidget {
  final VoidCallback onEntitlementActivated;
  final Future<void> Function()? onLogout;

  const SubscriptionScreen({
    super.key,
    required this.onEntitlementActivated,
    this.onLogout,
  });

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  static const String monthlyProductId =
      'com.adrianabenavides.equilibra.medico.monthly';
  static const String yearlyProductId =
      'com.adrianabenavides.equilibra.medico.yearly';

  static const Set<String> _productIds = {
    monthlyProductId,
    yearlyProductId,
  };

  InAppPurchase get _iap => InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  List<ProductDetails> _products = [];
  String _selectedProductId = yearlyProductId;

  bool _isLoadingProducts = true;
  bool _isStoreAvailable = false;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  bool _isVerifying = false;
  String? _errorMessage;

  bool get _isApplePurchaseEnvironment {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void initState() {
    super.initState();

    if (_isApplePurchaseEnvironment) {
      _purchaseSubscription = _iap.purchaseStream.listen(
        _handlePurchaseUpdates,
        onError: (Object error) {
          if (!mounted) return;
          setState(() {
            _isPurchasing = false;
            _isRestoring = false;
            _isVerifying = false;
            _errorMessage =
                'No pudimos procesar la compra. Intenta nuevamente.';
          });
        },
      );

      _loadProducts();
    } else {
      _loadPreviewProductsState();
    }
  }

  @override
  void dispose() {
    _purchaseSubscription?.cancel();
    super.dispose();
  }

  void _loadPreviewProductsState() {
    setState(() {
      _isLoadingProducts = false;
      _isStoreAvailable = false;
      _errorMessage = null;
    });
  }

  Future<void> _loadProducts() async {
    if (!_isApplePurchaseEnvironment) return;

    setState(() {
      _isLoadingProducts = true;
      _errorMessage = null;
    });

    try {
      final available = await _iap.isAvailable();

      if (!mounted) return;

      if (!available) {
        setState(() {
          _isStoreAvailable = false;
          _isLoadingProducts = false;
          _errorMessage =
              'App Store no está disponible en este momento. Intenta nuevamente.';
        });
        return;
      }

      final response = await _iap.queryProductDetails(_productIds);

      if (!mounted) return;

      final products = [...response.productDetails]..sort((a, b) {
          if (a.id == yearlyProductId) return -1;
          if (b.id == yearlyProductId) return 1;
          return a.rawPrice.compareTo(b.rawPrice);
        });

      String? errorMessage;

      if (response.error != null) {
        errorMessage = 'No pudimos cargar las suscripciones desde App Store.';
      } else if (products.length != _productIds.length) {
        errorMessage =
            'Falta información de alguna suscripción en App Store. Intenta nuevamente.';
      }

      setState(() {
        _isStoreAvailable = true;
        _products = products;
        _isLoadingProducts = false;
        _errorMessage = errorMessage;

        if (_products.any((p) => p.id == yearlyProductId)) {
          _selectedProductId = yearlyProductId;
        } else if (_products.isNotEmpty) {
          _selectedProductId = _products.first.id;
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isStoreAvailable = false;
        _isLoadingProducts = false;
        _errorMessage =
            'No pudimos conectarnos con App Store. Revisa tu conexión e intenta nuevamente.';
      });
    }
  }

  ProductDetails? get _selectedProduct {
    for (final product in _products) {
      if (product.id == _selectedProductId) return product;
    }
    return null;
  }

  Future<void> _buySelectedSubscription() async {
    if (!_isApplePurchaseEnvironment) {
      _showMessage(
        'Las compras de Apple se prueban desde iPhone, iPad o Mac mediante Sandbox o TestFlight.',
      );
      return;
    }

    final product = _selectedProduct;

    if (product == null || !_isStoreAvailable) {
      _showMessage('La suscripción todavía no está disponible.');
      return;
    }

    if (_isPurchasing || _isRestoring || _isVerifying) return;

    setState(() {
      _isPurchasing = true;
      _errorMessage = null;
    });

    try {
      final purchaseParam = PurchaseParam(productDetails: product);
      final started = await _iap.buyNonConsumable(
        purchaseParam: purchaseParam,
      );

      if (!mounted) return;

      if (!started) {
        setState(() {
          _isPurchasing = false;
          _errorMessage = 'No se pudo iniciar la compra. Intenta nuevamente.';
        });
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isPurchasing = false;
        _errorMessage = 'No se pudo iniciar la compra. Intenta nuevamente.';
      });
    }
  }

  Future<void> _restorePurchases() async {
    if (!_isApplePurchaseEnvironment) {
      _showMessage('Restaurar compras está disponible en iPhone, iPad y Mac.');
      return;
    }

    if (_isPurchasing || _isRestoring || _isVerifying) return;

    setState(() {
      _isRestoring = true;
      _errorMessage = null;
    });

    try {
      await _iap.restorePurchases();

      if (!mounted) return;

      Future<void>.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        if (_isRestoring && !_isVerifying) {
          setState(() {
            _isRestoring = false;
          });
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isRestoring = false;
        _errorMessage = 'No pudimos restaurar tus compras. Intenta nuevamente.';
      });
    }
  }

  Future<void> _handlePurchaseUpdates(
    List<PurchaseDetails> purchases,
  ) async {
    for (final purchase in purchases) {
      if (!_productIds.contains(purchase.productID)) continue;

      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (!mounted) return;
          setState(() {
            _isPurchasing = true;
            _errorMessage = null;
          });
          break;

        case PurchaseStatus.error:
          if (!mounted) return;
          setState(() {
            _isPurchasing = false;
            _isRestoring = false;
            _isVerifying = false;
            _errorMessage =
                purchase.error?.message ?? 'La compra no pudo completarse.';
          });
          break;

        case PurchaseStatus.canceled:
          if (!mounted) return;
          setState(() {
            _isPurchasing = false;
            _isRestoring = false;
            _isVerifying = false;
          });
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndFinishPurchase(purchase);
          break;
      }
    }
  }

  Future<void> _verifyAndFinishPurchase(PurchaseDetails purchase) async {
    if (!mounted) return;

    setState(() {
      _isPurchasing = false;
      _isRestoring = false;
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final currentUser = Supabase.instance.client.auth.currentUser;

      if (currentUser == null) {
        throw Exception('No hay una sesión activa.');
      }

      final response = await Supabase.instance.client.functions.invoke(
        'verify-apple-subscription',
        body: {
          'product_id': purchase.productID,
          'purchase_id': purchase.purchaseID,
          'transaction_date': purchase.transactionDate,
          'verification_data': purchase.verificationData.serverVerificationData,
          'verification_source': purchase.verificationData.source,
        },
      );

      final data = response.data;
      final Map<String, dynamic> result = data is Map<String, dynamic>
          ? data
          : data is Map
              ? Map<String, dynamic>.from(data)
              : <String, dynamic>{};

      final valid = result['valid'] == true;
      final hasAccess = result['has_access'] == true;

      if (!valid || !hasAccess) {
        throw Exception('La compra no pudo verificarse.');
      }

      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }

      if (!mounted) return;

      setState(() {
        _isVerifying = false;
      });

      widget.onEntitlementActivated();
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isVerifying = false;
        _errorMessage =
            'La compra se recibió, pero todavía no pudimos verificarla. No se te dará acceso hasta confirmar la suscripción. Intenta restaurar compras en unos minutos.';
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _planName(ProductDetails product) {
    return product.id == yearlyProductId ? 'Anual' : 'Mensual';
  }

  String _planDuration(ProductDetails product) {
    return product.id == yearlyProductId ? 'por año' : 'por mes';
  }

  String _planBenefit(ProductDetails product) {
    if (product.id == yearlyProductId) {
      return 'La opción más conveniente para uso continuo.';
    }
    return 'Flexibilidad con renovación mensual.';
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isPurchasing || _isRestoring || _isVerifying;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          const _SubscriptionBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const EquilibraMark(size: 38),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Equilibra Médico',
                              style: TextStyle(
                                color: AppTheme.textDark,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (widget.onLogout != null)
                            IconButton(
                              tooltip: 'Cerrar sesión',
                              onPressed: busy
                                  ? null
                                  : () async {
                                      await widget.onLogout?.call();
                                    },
                              icon: const Icon(
                                Icons.logout,
                                color: AppTheme.primary,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.95),
                          borderRadius: BorderRadius.circular(34),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.9),
                          ),
                          boxShadow: [AppTheme.cardShadow],
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                gradient: AppTheme.mainGradient,
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: const Icon(
                                Icons.workspace_premium_outlined,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Herramientas clínicas para tu práctica',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textDark,
                                fontSize: 28,
                                height: 1.12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Las cuentas de pacientes son gratuitas. La suscripción aplica únicamente a las cuentas de médicos.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 14,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: AppTheme.softBlue,
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.celebration_outlined,
                                    color: AppTheme.primaryDark,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      '7 días gratis para usuarios elegibles. Después se cobrará el plan seleccionado.',
                                      style: TextStyle(
                                        color: AppTheme.primaryDark,
                                        height: 1.35,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                            if (_isLoadingProducts)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child: Column(
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 14),
                                    Text(
                                      'Cargando planes desde App Store...',
                                      style: TextStyle(
                                        color: AppTheme.textMuted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!_isApplePurchaseEnvironment)
                              const _PreviewPlans()
                            else ...[
                              for (final product in _products) ...[
                                _SubscriptionPlanCard(
                                  title: _planName(product),
                                  price: product.price,
                                  duration: _planDuration(product),
                                  subtitle: _planBenefit(product),
                                  selected: _selectedProductId == product.id,
                                  recommended: product.id == yearlyProductId,
                                  onTap: busy
                                      ? null
                                      : () {
                                          setState(() {
                                            _selectedProductId = product.id;
                                          });
                                        },
                                ),
                                const SizedBox(height: 12),
                              ],
                            ],
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF2F0),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF9D3D34),
                                    fontSize: 13,
                                    height: 1.35,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: FilledButton(
                                onPressed: busy ||
                                        (_isApplePurchaseEnvironment &&
                                            _selectedProduct == null)
                                    ? null
                                    : _buySelectedSubscription,
                                child: Text(
                                  _isVerifying
                                      ? 'Verificando suscripción...'
                                      : _isPurchasing
                                          ? 'Procesando con Apple...'
                                          : 'Comenzar 7 días gratis',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: busy ? null : _restorePurchases,
                              icon: _isRestoring
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.restore_rounded),
                              label: Text(
                                _isRestoring
                                    ? 'Restaurando...'
                                    : 'Restaurar compras',
                              ),
                            ),
                            if (_isApplePurchaseEnvironment &&
                                !_isLoadingProducts &&
                                _products.isEmpty) ...[
                              const SizedBox(height: 6),
                              OutlinedButton.icon(
                                onPressed: busy ? null : _loadProducts,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Volver a cargar planes'),
                              ),
                            ],
                            const SizedBox(height: 16),
                            const Text(
                              'La suscripción se renueva automáticamente al finalizar cada periodo, salvo que se cancele desde la configuración de la cuenta de Apple. La prueba gratuita solo se aplica cuando Apple determina que la cuenta es elegible.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.lightText,
                                fontSize: 11.5,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionPlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String duration;
  final String subtitle;
  final bool selected;
  final bool recommended;
  final VoidCallback? onTap;

  const _SubscriptionPlanCard({
    required this.title,
    required this.price,
    required this.duration,
    required this.subtitle,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.softBlue.withOpacity(0.82)
                : AppTheme.background.withOpacity(0.7),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected
                  ? AppTheme.primary
                  : AppTheme.softBlue.withOpacity(0.95),
              width: selected ? 1.8 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppTheme.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? AppTheme.primary : AppTheme.textMuted,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: AppTheme.textDark,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (recommended) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'RECOMENDADO',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    price,
                    style: const TextStyle(
                      color: AppTheme.primaryDark,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    duration,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewPlans extends StatelessWidget {
  const _PreviewPlans();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _PreviewPlan(
          title: 'Anual',
          price: r'$499 MXN',
          duration: 'por año',
          subtitle: 'La opción más conveniente para uso continuo.',
          recommended: true,
        ),
        SizedBox(height: 12),
        _PreviewPlan(
          title: 'Mensual',
          price: r'$49 MXN',
          duration: 'por mes',
          subtitle: 'Flexibilidad con renovación mensual.',
          recommended: false,
        ),
        SizedBox(height: 10),
        Text(
          'Vista previa. Los precios reales se cargan directamente desde App Store en iPhone.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.lightText,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PreviewPlan extends StatelessWidget {
  final String title;
  final String price;
  final String duration;
  final String subtitle;
  final bool recommended;

  const _PreviewPlan({
    required this.title,
    required this.price,
    required this.duration,
    required this.subtitle,
    required this.recommended,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: recommended
            ? AppTheme.softBlue.withOpacity(0.82)
            : AppTheme.background.withOpacity(0.7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: recommended
              ? AppTheme.primary
              : AppTheme.softBlue.withOpacity(0.95),
          width: recommended ? 1.8 : 1.1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            recommended ? Icons.check_circle : Icons.circle_outlined,
            color: recommended ? AppTheme.primary : AppTheme.textMuted,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (recommended) ...[
                      const SizedBox(width: 8),
                      Text(
                        'RECOMENDADO',
                        style: TextStyle(
                          color: AppTheme.primaryDark,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                price,
                style: const TextStyle(
                  color: AppTheme.primaryDark,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                duration,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubscriptionBackground extends StatelessWidget {
  const _SubscriptionBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFF4F7FA),
            Color(0xFFEAF4F7),
            Color(0xFFF7FBFC),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -100,
            right: -80,
            child: Container(
              width: 230,
              height: 230,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x222F6F8F),
              ),
            ),
          ),
          Positioned(
            bottom: -110,
            left: -70,
            child: Container(
              width: 250,
              height: 250,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x205FA8A3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
