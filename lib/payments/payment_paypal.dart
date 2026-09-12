import 'dart:async';
import '../log.dart';
import 'dart:convert';
import 'dart:ui';
import 'package:app_links/app_links.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:readmore/readmore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../client/client_nav.dart';
import '../config.dart';
import '../httpclient.dart';
import '../localization/app_language_controller.dart';
import 'mpesa_pending.dart';

HttpClient httpCLient=new HttpClient();
final txtMobile = TextEditingController();
Globals globals=new Globals();

int current_step=-1;
String subscription_terms="";
String subscription_fee="0";
String subscription_days="1";
String subscription_option="";
String invoice_id="";
String paying_number="";
String invoice_date="";
String invoice_number="";
String invoice_amount="";
/// Same figure as [invoice_amount], expressed in the currency the client reads
/// prices in. Display only - the invoice's own currency is what gets charged.
String invoice_display_currency="";
String invoice_display_amount="";
String invoice_fx_rate="1";

/// Exactly what M-Pesa will ask for, in whole shillings, as worked out by the
/// server. Empty when this invoice has no rate to KES and so cannot be paid
/// that way. Shown before the push so the STK prompt is not the first place
/// the traveller sees the figure.
String invoice_mpesa_kes="";

/// True only when the server actually converted, so callers never label an
/// unconverted number with another currency's name.
bool get invoiceIsConverted =>
    invoice != null &&
    invoice_display_currency.isNotEmpty &&
    invoice_display_currency != invoice!.currency &&
    invoice_display_amount.isNotEmpty;
bool confirmPayment=false;

/// True once an STK push has gone out for this invoice and the result is not
/// yet known.
///
/// M-Pesa settles out of band: the traveller enters a PIN on their phone and
/// nothing tells the app about it. Without a way to ask, the payment screen
/// sat on the pay button with no route forward, so a paid invoice still read
/// as unpaid.
/// Where the traveller stands in the M-Pesa flow.
///
/// "" - nothing sent, so the pay button is the whole story.
/// "confirm" - a push was accepted and only Safaricom knows the outcome.
/// "reset" - Safaricom refused it and that request is finished; a new one has
///           to be raised, because the dead CheckoutRequestID is what every
///           later check would otherwise ask about.
///
/// One value rather than a pair of booleans: the three states are exclusive,
/// and two flags allowed combinations that meant nothing.
String mpesaStage="";

/// Safaricom's own words for why a confirmation failed, shown as given.
String mpesaFailureMessage="";
bool show_reset_invoice=false;
String payment_status="Unpaid";
Invoice ?invoice;

BuildContext ? progressDialogue ;

bool showFab=true;
final txtSearch = TextEditingController();

class _InvoicePaymentHistory {
  final String id;
  final String receiptNo;
  final String provider;
  final String method;
  final String currency;
  final String amountPaid;
  final String balanceBefore;
  final String balanceAfter;
  final String status;
  final String payerNames;
  final String paidAt;

  _InvoicePaymentHistory({
    required this.id,
    required this.receiptNo,
    required this.provider,
    required this.method,
    required this.currency,
    required this.amountPaid,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.status,
    required this.payerNames,
    required this.paidAt,
  });

  factory _InvoicePaymentHistory.fromArray(List data) {
    return _InvoicePaymentHistory(
      id: data[0].toString(),
      receiptNo: data[4].toString(),
      provider: data[5].toString(),
      method: data[6].toString(),
      currency: data[7].toString(),
      amountPaid: data[8].toString(),
      balanceBefore: data[9].toString(),
      balanceAfter: data[10].toString(),
      status: data[11].toString(),
      payerNames: data[12].toString(),
      paidAt: data[13].toString(),
    );
  }
}


class PaypalPayment extends StatefulWidget {
  String invoice_id;
  String package_name;
  PaypalPayment({Key? key, required this.invoice_id,required this.package_name}) : super(key: key);
  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<PaypalPayment> with TickerProviderStateMixin  {

  final appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;
  final TextEditingController _partialAmountController = TextEditingController();
  bool isLoadingPaymentHistory = false;
  bool useCustomAmount = false;
  List<_InvoicePaymentHistory> paymentHistory = [];
  String _pendingPaymentReference = "";
  double _pendingPaymentAmount = 0;
  String _pendingPaymentProvider = "paypal";

  Map<String, dynamic> _decodeJsonResponse(String response) {
    final trimmed = response.trimLeft();
    final jsonStart = trimmed.indexOf('{');
    final payload = jsonStart >= 0 ? trimmed.substring(jsonStart) : trimmed;
    return json.decode(payload) as Map<String, dynamic>;
  }

  @override
  initState()   {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: Globals.swatchColor,
        systemNavigationBarIconBrightness: Brightness.light, // or Brightness.dark
      ),
    );
    current_step=-1;
    selectedMonths=1;
    selectedDays=1;
    confirmPayment=false;
    mpesaStage="";
    mpesaFailureMessage="";
    _restorePendingConfirmation();
    subscription_fee="0";

    invoice_id="";
    paying_number="";
    invoice_date="";
    invoice_number="";
    invoice_amount="";

    // Held so it can be cancelled. This screen is opened once per payment
    // attempt, and a listener left behind keeps a disposed context alive: every
    // stale one fired on the next return from PayPal and popped a route that
    // was no longer its own, emptying the navigator and leaving the app showing
    // a white screen after a payment that had in fact succeeded.
    _linkSub = appLinks.uriLinkStream.listen((Uri uri) async {
      if (!mounted || uri.host != 'payment-success') return;

      final paid = uri.queryParameters['payment_status'] == 'paid';
      if (paid) await _refreshAfterPayment();
      if (!mounted) return;

      _showPaymentOutcome(paid, uri.queryParameters['reason'] ?? "");
    });

    WidgetsBinding.instance.addPostFrameCallback(
          (_) async {
        // Execute callback if page is mounted
        if (mounted) {
          setState(() {
            current_step=0;
            invoice_id=widget.invoice_id;
          });
        }
      },
    );

    txtMobile.text=Globals.mobile;

    checkInvoice();

  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _partialAmountController.dispose();
    super.dispose();
  }


  List<String> logQueue = [];
  showResult(String text) {
    logQueue.add(text);
    setState(() {});
  }

  Future<void> checkInvoice() async {
    await getInvoice( ) ;
  }

  Future<bool> _onWillPop() async {

    if(current_step==0){
      return true;
    }else if(current_step==2){
      setState(() {
        current_step=0;
      });
      return false;
    }else if(current_step==4){
      setState(() {
        current_step=0;
      });
      return false;
    }else{
      setState(() {
        current_step-=1;
      });
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {

    final MediaQueryData data = MediaQuery.of(context);
    return  WillPopScope(
      onWillPop: _onWillPop,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
          theme:ThemeData(
              primarySwatch: createMaterialColor( Globals.swatchColor),
          ),

        home: MediaQuery(
          data: data.copyWith(
              textScaleFactor: data.textScaleFactor> 1.0 ? 1.0 : data.textScaleFactor
          ),
          child: Scaffold(
            backgroundColor: Colors.grey.shade300,
            resizeToAvoidBottomInset: true,
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              leading: BackButton(
                  onPressed: () {
                    if(current_step==0){
                      Navigator.pop(context, false);
                    }else if(current_step==2){
                      setState(() {
                        current_step=0;
                      });
                    }else if(current_step==4){
                      setState(() {
                        current_step=0;
                      });
                    }else{
                      setState(() {
                        current_step-=1;
                      });
                    }
                  }
              ),
              title: Text("Invoice payment", ),
            ),
            body: Container(
              height: double.infinity,
              width: double.infinity,
              decoration: BoxDecoration(

                color: Colors.grey.shade300,
                image: DecorationImage(
                  image: Image.asset("assets/images/bg.png").image,
                  fit: BoxFit.none,
                  repeat: ImageRepeat.repeat,
                ),
              ),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardHeader(),
                    const SizedBox(height: 10),
                    getStep(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }



  Widget getStep(){
    if( confirmPayment==false ) {
      if (current_step == 0) {
        subscription_fee=invoice_amount;
        subscription_option="subscription_fee";
        subscription_terms="This booking is not transferable. By proceeding you have accepted to our terms and conditions.";

        return step0();
      } else if (current_step == 1) {
        return step1();
      }else if (current_step == 2) {
        return step2();
      }else if (current_step == 3) {
        return step3();
      }  else {
        return stepLoading();
      }
    }else{
      return step1();
    }
  }
  Widget stepLoading(){
    return Container( padding: EdgeInsets.all(20),
      alignment: Alignment.center,
      child: Text("Please wait..."),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Card(
      elevation: 1.5,
      shadowColor: Colors.black12,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _sectionHeading(String title, {String? subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(top: 8),
          decoration: BoxDecoration(
            color: Globals.swatchColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryTile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget DashboardHeader() {
    return buildReservationDetailsDashboardHeader(
      title: AppLanguageController.instance.translateDerivedText(widget.package_name),
      iconImagePath: "assets/images/my_bookings.png",
    );
  }

  /// Secondary line showing the invoice converted into the client's currency.
  ///
  /// Deliberately worded as an estimate: the charge is raised in the invoice's
  /// own currency, so the amount that actually leaves the payer's account
  /// depends on their provider's rate on the day, not on this one.
  Widget _convertedAmountNote() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.currency_exchange_rounded, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "≈ $invoice_display_currency $invoice_display_amount "
              "(1 ${invoice?.currency ?? ""} = $invoice_fx_rate $invoice_display_currency). "
              "You will be charged ${invoice?.currency ?? ""} $invoice_amount.",
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentActionButton({
    required String label,
    required IconData icon,
    required Color backgroundColor,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  int ?selectedMonths;
  int ?selectedDays;
  String ?subscription_type="Monthly";

  Widget step0(){
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            "Payment details",
            subtitle: "Review the invoice before continuing",
          ),
          const SizedBox(height: 12),
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Globals.swatchColor.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.receipt_long_rounded, color: Globals.swatchColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLanguageController.instance.translateDerivedText(widget.package_name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Booking payment",
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _summaryTile(
                          "Service",
                          "Booking payment",
                          Icons.event_available_rounded,
                          Globals.swatchColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _summaryTile(
                          "Amount",
                          // The invoice's own currency - this is the figure
                          // that is actually charged.
                          "${invoice?.currency ?? ""} ${invoice_amount}",
                          Icons.payments_rounded,
                          Colors.green,
                        ),
                      ),
                    ],
                  ),
                  if (invoiceIsConverted) ...[
                    const SizedBox(height: 8),
                    _convertedAmountNote(),
                  ],
                  const SizedBox(height: 14),
                  _paymentHistorySection(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _paymentHistorySection(),
          const SizedBox(height: 16),
          const SizedBox(height: 16),
          _sectionHeading(
            "Payment conditions",
            subtitle: "Please review the terms before paying",
          ),
          const SizedBox(height: 12),
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReadMoreText(
                    subscription_terms,
                    trimLines: 3,
                    trimMode: TrimMode.Line,
                    trimCollapsedText: "Read more",
                    trimExpandedText: "Show less",
                    style: TextStyle(
                      color: Colors.grey.shade800,
                      height: 1.45,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _paymentActionButton(
                    label: "Next",
                    icon: Icons.arrow_forward_rounded,
                    backgroundColor: Globals.swatchColor,
                    onPressed: () {
                      setState(() {
                        if (double.parse(subscription_fee) > 0) {
                          current_step = 1;
                        } else {
                          current_step = 3;
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentFact(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Wrap(spacing: 12, runSpacing: 4, children: [
      Text(AppLanguageController.instance.translateDerivedText(label), style: const TextStyle(fontSize: 14)),
      Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    ]),
  );

  Widget step1(){
    subscription_fee=  invoice_amount;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            AppLanguageController.instance.translateDerivedText("Pay invoice"),
            subtitle: AppLanguageController.instance.translateDerivedText("Review the amount before continuing"),
          ),
          const SizedBox(height: 12),
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppLanguageController.instance.translateDerivedText("Remaining balance"),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        // The invoice's currency, not the app's - a USD
                        // invoice must not display under a KES symbol.
                        "${invoice?.currency ?? Globals.currency ?? ""}",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Globals.swatchColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        invoice_amount,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (invoice != null) ...[
                    _paymentFact('Invoice number', invoice!.invoice_no),
                    _paymentFact('Trip reference', invoice!.reservationid),
                    _paymentFact('Invoice total', '${invoice!.currency} ${invoice!.invoiced_amount}'),
                    _paymentFact('Already paid', '${invoice!.currency} ${invoice!.amount_paid}'),
                    Text(AppLanguageController.instance.translateDerivedText(
                      'Your booking confirmation depends on the required deposit. Check your booking for its confirmation status.'),
                      style: const TextStyle(fontSize: 14)),
                  ],
                  const SizedBox(height: 18),
                  _paymentHistorySection(),
                  const SizedBox(height: 14),
                  if (Globals.currency == "KES") ...[
                    Text(
                      "Paying Mpesa mobile",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: txtMobile,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Globals.swatchColor),
                        ),
                        labelText: 'Paying mobile number',
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (_supportsPartialPayments) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: useCustomAmount,
                      onChanged: (value) {
                        setState(() {
                          useCustomAmount = value;
                          if (useCustomAmount) {
                            _partialAmountController.text = invoice_amount;
                          }
                        });
                      },
                      title: const Text("Pay a custom amount"),
                      subtitle: Text(
                        "Useful for partial card or PayPal payments",
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ),
                    if (useCustomAmount) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _partialAmountController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Globals.swatchColor),
                          ),
                          labelText: 'Partial amount',
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                  ],
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _partialAmountController,
                    builder: (_, __, ___) => _paymentFact('Paying now',
                      '${invoice?.currency ?? ""} ${_selectedPaymentAmount().toStringAsFixed(2)}')),
                  // Hidden while an M-Pesa request is outstanding: the way forward
            // is to confirm it, not to send a second one.
            if (subscription_fee != "" && subscription_fee != "0" &&
                (Globals.currency != "KES" || mpesaStage.isEmpty))
                    Globals.currency == "KES"
                        ? _paymentActionButton(
                            label: paymentHistory.isNotEmpty ? "Retry Payment" : "Make Payment",
                            icon: Icons.phone_android_rounded,
                            backgroundColor: Globals.swatchColor,
                            onPressed: () {
                              txtMobile.text = txtMobile.text.trim();
                              // Digits only, so "+254 712 345 678" is accepted
                              // here and normalised server side.
                              final digits = txtMobile.text.replaceAll(RegExp(r'[^0-9]'), '');
                              if (digits.length == 9 || digits.length == 10 || digits.length == 12) {
                                showDialog(
                                  context: context,
                                  builder: (BuildContext diagContext) {
                                    return AlertDialog(
                                      title: const Text("M-Pesa payment confirmation"),
                                      // The shilling figure, because the invoice may be
                                      // in another currency and being prompted for an
                                      // unexpected amount is how a payer abandons one.
                                      content: Text(invoice_mpesa_kes.isEmpty
                                          ? "Please enter your PIN on the paying mobile phone to complete M-Pesa payment"
                                          : "You will be asked to pay KES $invoice_mpesa_kes on $paying_number.\n\n"
                                              "Enter your PIN on that phone to complete the payment."),
                                      actions: <Widget>[
                                        ElevatedButton(
                                          child: const Text('Ok'),
                                          onPressed: () {
                                            // Pay THIS booking invoice.
                                            stkPush(invoice_id);
                                            Navigator.of(diagContext).pop();
                                          },
                                        ),
                                      ],
                                    );
                                  },
                                );
                              } else {
                                showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    return AlertDialog(
                                      title: const Text("Error"),
                                      content: const Text("Enter a valid mobile number"),
                                      actions: <Widget>[
                                        ElevatedButton(
                                          child: const Text('Ok'),
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                          },
                                        ),
                                      ],
                                    );
                                  },
                                );
                              }
                            },
                          )
                        : _paymentActionButton(
                            label: paymentHistory.isNotEmpty ? "Retry Payment" : "Make Payment",
                            icon: Icons.paypal_rounded,
                            backgroundColor: Globals.swatchColor2,
                            onPressed: () async {
                              if (invoice_id.isNotEmpty) {
                                final order = await paypalCreateOrder(invoice_id);
                                String approvalUrl = order["links"].firstWhere((e) => e["rel"] == "payer-action")["href"];
                                await launchUrl(Uri.parse(approvalUrl), mode: LaunchMode.externalApplication);
                              }
                            },
                          ),
                ],
              ),
            ),
          ),
          // The only route forward after an STK push. It sits on step1 because that
          // is where the traveller is left standing: getStep() returns step1 for
          // every loaded invoice, so step2 - which held the original Confirm
          // Payment button - is never reached.
          // Card two: the push has gone out and only Safaricom knows the outcome.
          // Confirming is the main action; resetting stays available beside it,
          // because a request that was cancelled or timed out is finished and the
          // traveller needs a way to start over without leaving the screen.
          if (mpesaStage.isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          mpesaStage == "reset"
                              ? Icons.error_outline_rounded
                              : Icons.phonelink_ring_rounded,
                          color: mpesaStage == "reset"
                              ? const Color(0xFFC0392B)
                              : Globals.swatchColor,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            // Safaricom's reason once there is one, the instruction
                            // until then.
                            mpesaFailureMessage.isNotEmpty
                                ? mpesaFailureMessage
                                : (paying_number.isEmpty
                                    ? "Enter your M-Pesa PIN on your phone, then confirm below."
                                    : "Enter your M-Pesa PIN on $paying_number, then confirm below."),
                            style: const TextStyle(fontSize: 13, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _paymentActionButton(
                      label: AppLanguageController.instance.translateDerivedText("Check payment status"),
                      icon: Icons.check_circle_rounded,
                      backgroundColor: Globals.swatchColor,
                      onPressed: () {
                        if (invoice_id.isNotEmpty) stkCheck(invoice_id);
                      },
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () => mpesaReset(
                          invoice_id.isNotEmpty ? invoice_id : widget.invoice_id),
                      icon: Icon(Icons.refresh_rounded,
                          size: 18,
                          color: mpesaStage == "reset"
                              ? const Color(0xFFC0392B)
                              : Colors.grey.shade600),
                      label: Text(
                        "Reset and send a new request",
                        style: TextStyle(
                          fontSize: 13,
                          // Emphasised once Safaricom has said the request is dead,
                          // quiet while it may still land.
                          fontWeight: mpesaStage == "reset"
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: mpesaStage == "reset"
                              ? const Color(0xFFC0392B)
                              : Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (logQueue.isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionCard(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: logQueue.map((t) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(t, style: TextStyle(color: Colors.grey.shade700, fontSize: 11)),
                  )).toList(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }



  Widget step2(){
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            "Confirm payment",
            subtitle: "Double-check the details before final confirmation",
          ),
          const SizedBox(height: 12),
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _summaryTile("Invoice number", invoice_number, Icons.receipt_long_rounded, Globals.swatchColor),
                  const SizedBox(height: 10),
                  _summaryTile("Amount", "${invoice?.currency ?? ""} $invoice_amount", Icons.payments_rounded, Colors.green),
                  if (invoiceIsConverted) ...[
                    const SizedBox(height: 10),
                    _convertedAmountNote(),
                  ],
                  const SizedBox(height: 10),
                  _summaryTile("Date", invoice_date, Icons.calendar_month_rounded, Colors.teal),
                  const SizedBox(height: 10),
                  _summaryTile("Paying mobile", paying_number.isEmpty ? "-" : paying_number, Icons.phone_android_rounded, Colors.orange),
                  const SizedBox(height: 10),
                  _summaryTile(
                    "Payment status",
                    payment_status,
                    Icons.verified_rounded,
                    payment_status == "Paid" ? Colors.green : Colors.red,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _paymentActionButton(
            label: "Confirm Payment",
            icon: Icons.check_circle_rounded,
            backgroundColor: Globals.swatchColor,
            onPressed: () {
              stkCheck(invoice_id);
            },
          ),
        ],
      ),
    );
  }

  Widget step3(){
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            "Free license",
            subtitle: "This payment path is available for promotional bookings",
          ),
          const SizedBox(height: 12),
          _sectionCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _summaryTile("License payment", "Free license", Icons.verified_rounded, Globals.swatchColor),
                  const SizedBox(height: 10),
                  _summaryTile("Subscription type", "Promotional", Icons.local_offer_rounded, Colors.orange),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _paymentActionButton(
            label: "Confirm",
            icon: Icons.check_circle_rounded,
            backgroundColor: Globals.swatchColor,
            onPressed: freeLicenseConfirm,
          ),
        ],
      ),
    );
  }

  bool get _supportsPartialPayments => Globals.currency != "KES";

  void _openReceiptDialog(_InvoicePaymentHistory payment) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text("Receipt"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Receipt no: ${payment.receiptNo}"),
              Text("Amount: ${payment.currency} ${payment.amountPaid}"),
              Text("Status: ${payment.status}"),
              Text("Paid at: ${payment.paidAt}"),
              const SizedBox(height: 8),
              Text("Method: ${payment.provider} / ${payment.method}"),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text("Close"),
            ),
          ],
        );
      },
    );
  }

  Widget _paymentHistorySection() {
    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              "Payment history",
              subtitle: "All invoice payments and receipts in one place",
            ),
            const SizedBox(height: 14),
            if (isLoadingPaymentHistory)
              const Center(child: Padding(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator(),
              ))
            else if (paymentHistory.isEmpty)
              Text(
                "No payments recorded yet.",
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
              )
            else
              Column(
                children: paymentHistory.map((payment) {
                  final isPaid = payment.status == "1" || payment.status.toLowerCase() == "paid";
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    payment.receiptNo,
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    "${payment.provider} • ${payment.paidAt}",
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: isPaid ? Colors.green.withValues(alpha: 0.12) : Colors.amber.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                payment.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isPaid ? Colors.green.shade800 : Colors.amber.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _summaryTile(
                                "Paid",
                                "${payment.currency} ${payment.amountPaid}",
                                Icons.payments_rounded,
                                Colors.green,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _summaryTile(
                                "Balance",
                                "${payment.currency} ${payment.balanceAfter}",
                                Icons.account_balance_wallet_rounded,
                                Colors.orange,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "Payer: ${payment.payerNames.isEmpty ? '-' : payment.payerNames}",
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _openReceiptDialog(payment),
                              child: const Text("View receipt"),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  HttpClient httpClient=new HttpClient();





  Future<void> getInvoice( ) async {
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "get_invoice",
      "imei":Globals.deviceid,
      "invoiceid":widget.invoice_id,
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response=await  httpCLient.postPage(Globals.server+"get_tourism.php", param,headers);
    appLog("${param}---->x ${response} x");
    // String response=await  httpCLient.postPage("https://www.google.com", param);

    Map<String, dynamic> http_response = _decodeJsonResponse(response);

    if(http_response["status"] =="Ok") {
      //confirm_payment
      setState(() {
        //print(response);
        if (List .from(http_response["data"]) .isNotEmpty) {
          List<String>e = List.from(http_response["data"]);
          invoice = Invoice(
              id: e[0],
              reservationid: e[1],
              invoice_no: e[2],
              dated: e[3],
              currency: e[4],
              amount_due: e[5],
              status: e[6],
              // These seven were each one or more places out. The server
              // sends amount_paid at 7 and invoiced_amount at 12, so the page
              // was showing the tourist's name as the invoice total and the
              // payment date as the amount already paid.
              amount_paid: e.length > 18 && e[18].trim().isNotEmpty
                  // Everything ever paid against this invoice. The invoice row
                  // itself keeps only the latest payment, so an instalment plan
                  // understated it.
                  ? e[18]
                  : e[7],
              tourist: e[8],
              payer_names: e[9],
              date_paid: e[10],
              method: e[11],
              invoiced_amount: e[12],
              tax: e[13]
          );
          // 14/15/16 are the display-currency view appended by get_invoice.
          // Older responses stop at 13, so fall back to the invoice's own
          // currency and amount rather than inventing a conversion.
          invoice_display_currency = e.length > 14 ? e[14].trim() : e[4];
          invoice_display_amount = e.length > 15 ? e[15].trim() : e[5];
          invoice_fx_rate = e.length > 16 ? e[16].trim() : "1";
          invoice_mpesa_kes = e.length > 17 ? e[17].trim() : "";
        }
        if (invoice != null) {
          invoice_id = invoice!.id;
          invoice_date = invoice!.dated;
          invoice_amount = invoice!.amount_due;
          invoice_number = invoice!.invoice_no;
          paying_number = "";
          _partialAmountController.text = invoice!.amount_due;
          final amountPaid = double.tryParse(invoice!.amount_paid.replaceAll(',', '').trim()) ?? 0;
          final amountDue = double.tryParse(invoice!.amount_due.replaceAll(',', '').trim()) ?? 0;
          payment_status = amountDue <= 0
              ? "Paid"
              : amountPaid > 0
                  ? "Partial"
                  : "Unpaid";
          //print(invoice_number);
          current_step = 0;
          confirmPayment = true;
        }
      });
      await _loadPaymentHistory();
    }else{

      setState(() {
        current_step =0;
      });
    }

  }

  double _selectedPaymentAmount() {
    if (!_supportsPartialPayments) {
      return double.tryParse(invoice_amount.replaceAll(',', '').trim()) ?? 0;
    }
    final raw = useCustomAmount ? _partialAmountController.text : invoice_amount;
    final cleaned = raw.replaceAll(',', '').trim();
    final value = double.tryParse(cleaned) ?? 0;
    final balance = double.tryParse(invoice_amount.replaceAll(',', '').trim()) ?? 0;
    if (value <= 0) {
      return balance;
    }
    if (balance > 0 && value > balance) {
      return balance;
    }
    return value;
  }

  Future<void> _loadPaymentHistory() async {
    if (invoice_id.isEmpty) {
      return;
    }

    setState(() {
      isLoadingPaymentHistory = true;
    });

    try {
      String param="rid="+json.encode({
        "HTTP_USER_AGENT":"ANDROID",
        "act": "get_tourism",
        "do": "load_invoice_payments",
        "imei":Globals.deviceid,
        "invoiceid":invoice_id,
      });
      Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
      String response=await  httpCLient.postPage(Globals.server+"get_tourism.php", param,headers);
      Map<String, dynamic> http_response = _decodeJsonResponse(response);
      if(http_response["status"] =="Ok" && http_response["data"] != null) {
        final rows = List.from(http_response["data"]);
        if (mounted) {
          setState(() {
            paymentHistory = rows.map((row) => _InvoicePaymentHistory.fromArray(List.from(row))).toList();
          });
        }
      }
    } catch (e) {
      appLog("Error loading payment history: $e");
    }

    if (mounted) {
      setState(() {
        isLoadingPaymentHistory = false;
      });
    }
  }

  /// Refresh what the server holds after a payment returns.
  ///
  /// This used to POST `record_invoice_payment` with a client-supplied amount,
  /// which was both a handler that never existed and the wrong shape: the app
  /// asserting "I paid N" is exactly what a payment path must not trust. Both
  /// providers now settle server side - the PayPal callback captures and
  /// verifies with PayPal, the M-Pesa check queries Safaricom - and each
  /// writes the ledger itself. So there is nothing for the app to record; it
  /// only re-reads the authoritative state.
  Future<void> _refreshAfterPayment() async {
    if (invoice_id.isEmpty) {
      return;
    }
    try {
      await getInvoice();
      await _loadPaymentHistory();
    } catch (e) {
      appLog("Error refreshing invoice after payment: $e");
    }
  }

  Future<Map<String, dynamic>> paypalCreateOrder(String invoiceid) async {
    final amount = _selectedPaymentAmount();
    _pendingPaymentAmount = amount;
    _pendingPaymentProvider = "paypal";
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act": "get_tourism",
      "do": "create_paypal_order",
      "imei":Globals.deviceid,
      "invoiceid": invoiceid,
      "amount": amount,
      "package_name": widget.package_name,
      "pay_name": "Payment for tour package ",
      "pay_desc": "Booking payment for tour package (${AppLanguageController.instance.translateDerivedText(widget.package_name)})",
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String response=await  httpCLient.postPage(Globals.server+"get_tourism.php", param,headers);
    appLog("${param}---->x ${response} x");
    // String response=await  httpCLient.postPage("https://www.google.com", param);

    Map<String, dynamic> http_response = _decodeJsonResponse(response);

    if(http_response["status"] =="Ok") {
      final data = http_response["data"];
      if (data is Map<String, dynamic>) {
        _pendingPaymentReference = data["id"]?.toString() ?? invoiceid;
      } else {
        _pendingPaymentReference = invoiceid;
      }
      return  data;
    }else{
      return http_response["data"];
    }

  }

  /// Picks an unconfirmed push back up when this invoice is reopened.
  ///
  /// Without it a traveller who closed the app after entering their PIN came
  /// back to a screen offering only to pay again - for money they may already
  /// have sent.
  Future<void> _restorePendingConfirmation() async {
    final pending = await MpesaPending.load();
    if (pending == null || !mounted) return;
    if (pending.invoiceId != widget.invoice_id) return;

    setState(() {
      mpesaStage = "confirm";
      if (paying_number.isEmpty) paying_number = pending.phone;
    });
  }

  /// What the traveller is told when PayPal sends them back.
  ///
  /// The server's refusal strings - "Payment not completed (PAYER_ACTION_
  /// REQUIRED)", "No completed capture on the order" - are written for the log,
  /// and putting one straight in front of a traveller tells them nothing they
  /// can act on and reads as a crash. So the reason is translated into a
  /// sentence about their money, and kept underneath in small print for when
  /// they call the office about it.
  void _showPaymentOutcome(bool paid, String reason) {
    if (!mounted) return;
    final tr = AppLanguageController.instance.translateDerivedText;

    String plain() {
      final r = reason.toLowerCase();
      // The payer approved and PayPal then refused the charge itself. Blaming
      // them for leaving early would be both wrong and infuriating.
      if (r.contains("refused the capture")) {
        return tr("PayPal accepted your approval but could not complete the "
            "charge. Nothing has been taken from your account. Please try "
            "again, or contact us if it keeps happening.");
      }
      if (r.startsWith("payment not completed")) {
        return tr("You left PayPal before the payment was finished. "
            "Nothing has been charged.");
      }
      if (r.contains("no completed capture")) {
        return tr("PayPal did not complete the charge. "
            "Nothing has been taken from your account.");
      }
      if (r.contains("authenticate") || r.contains("not found at paypal")) {
        return tr("We could not reach PayPal to confirm this payment. "
            "If money has left your account, contact us and we will settle it.");
      }
      if (r.contains("different invoice")) {
        return tr("That payment belongs to a different invoice.");
      }
      if (r.contains("invoiced in")) {
        return tr("The payment currency did not match this invoice.");
      }
      if (r.contains("invoice")) {
        return tr("We could not match this payment to your invoice.");
      }
      return tr("The payment did not go through. Nothing has been charged.");
    }

    showDialog(
      context: context,
      builder: (BuildContext diagContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              paid ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              color: paid ? Colors.green.shade600 : const Color(0xFFC0392B),
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                paid ? tr("Payment received") : tr("Payment not completed"),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              paid
                  ? tr("Your payment has been received and your invoice is up "
                      "to date.")
                  : plain(),
              style: const TextStyle(fontSize: 14, height: 1.35),
            ),
            if (!paid && reason.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  "${tr('Reference')}: $reason",
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                ),
              ),
            ],
          ],
        ),
        actions: paid
            ? <Widget>[
                TextButton(
                  child: Text(tr("Done")),
                  onPressed: () {
                    Navigator.pop(diagContext);
                    if (mounted && Navigator.canPop(context)) {
                      Navigator.pop(context, true);
                    }
                  },
                ),
              ]
            : <Widget>[
                // Staying put, because the next thing a traveller wants after a
                // refusal is another go at the same invoice - not to be dropped
                // back to the booking.
                TextButton(
                  child: Text(tr("Close")),
                  onPressed: () {
                    Navigator.pop(diagContext);
                    if (mounted && Navigator.canPop(context)) {
                      Navigator.pop(context, false);
                    }
                  },
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Globals.swatchColor),
                  child: Text(tr("Try again"),
                      style: const TextStyle(color: Colors.white)),
                  onPressed: () => Navigator.pop(diagContext),
                ),
              ],
      ),
    );
  }

  void _paymentDialog(String title, String message) {
    if (!mounted) {
      return;
    }
    showDialog(
      context: context,
      builder: (BuildContext diagContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              child: const Text('Ok'),
              onPressed: () => Navigator.of(diagContext).pop(),
            ),
          ],
        );
      },
    );
  }

  /// STK push against THIS booking invoice.
  ///
  /// Was pointed at mpesa/subscription_stk_push.php with an empty invoice id,
  /// which raised a fresh app-licence invoice and charged the subscription fee
  /// instead of the booking. It now calls the booking endpoint, which prices
  /// the push from package_booking_invoice.amount_due on the server.
  Future<void> stkPush(String invoiceid  ) async {
    final targetInvoice = invoiceid.isNotEmpty ? invoiceid : invoice_id;
    if (targetInvoice.isEmpty) {
      _paymentDialog("Error", "No invoice to pay");
      return;
    }

    SchedulerBinding.instance!.addPostFrameCallback((_) {
      globals.showProgressDialogue(context, true);
    });

    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"push",
      "imei":Globals.deviceid,
      "invoiceid":targetInvoice,
      "mobile":txtMobile.text.trim(),
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"mpesa/booking_stk_push.php";
    String response=await  httpCLient.postPage(url, param,headers);

    Map<String, dynamic> http_response = _decodeJsonResponse(response);
      globals.showProgressDialogue(context, false);

    if(http_response["status"] =="Ok") {
      _pendingPaymentProvider = "mpesa";
      _pendingPaymentAmount = double.tryParse("${http_response["data"][1]}") ?? 0;
      setState(() {
        paying_number = "${http_response["data"][3]}";
        current_step=0;
        confirmPayment=true;
        mpesaStage="confirm";
      });

      // Written to the device, so closing the app between the PIN and the
      // confirmation does not strand the payment.
      MpesaPending.save(MpesaPending(
        invoiceId: widget.invoice_id.isNotEmpty ? widget.invoice_id : invoice_id,
        invoiceNo: invoice_number,
        packageName: widget.package_name,
        phone: paying_number,
        amountKes: "${http_response["data"][1]}",
        sentAt: DateTime.now(),
      ));
    }else if(http_response["status"] =="Error") {
      setState(() {
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Error"),
              // Surface what the server actually said - wrong currency, bad
              // number, already paid - instead of one generic line.
              content: Text("${http_response["statusMessage"] ?? "Error while invoicing your mobile"}"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });
    }else{
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Internet connection error"),
              content: Text("Check your internet connection"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });
    }
  }

  /// Clears a failed request so a new STK push can be sent.
  ///
  /// A push that was declined, mistyped or left to time out stays on the invoice
  /// as a dead CheckoutRequestID, and every later check re-queries that instead
  /// of the new attempt. Resetting puts the invoice back to payable - it clears
  /// the request, never the debt, and the server refuses on anything settled.
  Future<void> mpesaReset(String invoiceId) async {
    if (invoiceId.isEmpty) return;

    String param = "rid=" + json.encode({
      "HTTP_USER_AGENT": "ANDROID",
      "act": "reset",
      "imei": Globals.deviceid,
      "invoiceid": invoiceId,
    });
    Map<String, String> headers = {
      "Content-Type": "application/x-www-form-urlencoded"
    };
    String response = await httpCLient
        .postPage(Globals.server + "mpesa/booking_stk_push.php", param, headers);
    Map<String, dynamic> http_response = _decodeJsonResponse(response);

    // The local record goes either way: if the server will not reset it, the
    // traveller must not be left staring at a confirm button for a request that
    // is never coming back.
    await MpesaPending.clear();
    if (!mounted) return;

    setState(() {
      mpesaStage = "";
      mpesaFailureMessage = "";
      payment_status = "Unpaid";
    });

    if (http_response["status"] != "Ok") {
      _paymentDialog("Could not reset",
          "${http_response["statusMessage"] ?? "Please try again."}");
      return;
    }
    await getInvoice();
  }

  Future<void> stkCheck(String invoice_id  ) async {
    SchedulerBinding.instance!.addPostFrameCallback((_) async {
      await globals.showProgressDialogue(context, true);
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"check",
      "imei":Globals.deviceid,
      "invoiceid":invoice_id,
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"mpesa/booking_stk_push.php";
    String response=await  httpCLient.postPage(url, param,headers);
    appLog("Response --> $response");
    Map<String, dynamic> http_response = _decodeJsonResponse(response);
    await globals.showProgressDialogue(context, false);

    if(http_response["status"] =="Ok") {
      // Settled, so there is nothing left to confirm. Cleared here as well as
      // in initState because this flag outlives the screen - it is a top-level
      // variable, not state.
      mpesaStage="";
      MpesaPending.clear();
      // The endpoint already settled the invoice and promoted the booking
      // after confirming the transaction with Safaricom, so there is nothing
      // for the app to record - it just refreshes what the server now holds.
      await _refreshAfterPayment();
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Confirmation success"),
              content: Text("Payment complete"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () async {
                    Navigator.pop(diagContext);
                    Navigator.of(context).pop(true);
                  },
                ),
              ],
            );
          },);
      });

    }
    else if(http_response["status"] =="Pending") {
      // Safaricom has not settled it yet; keep the invoice payable and let the
      // user confirm again rather than showing a failure.
      setState(() {
        payment_status="Unpaid";
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: const Text("Still processing"),
              content: Text("${http_response["statusMessage"]}"),
              actions: <Widget>[
                TextButton(child: const Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });
    }
    else if(http_response["status"] =="Error") {
      // Safaricom said why, and the server turned that into advice: "reset"
      // when the request is finished - cancelled, wrong PIN, timed out, no
      // funds - and "wait" when it may still land. Anything unrecognised is a
      // wait, because inviting a second push for a payment that might have
      // gone through would take the money twice.
      final advice = (http_response["data"] is List &&
              (http_response["data"] as List).length > 3)
          ? "${(http_response["data"] as List)[3]}"
          : "wait";
      setState(() {
        payment_status="Unpaid";
        mpesaFailureMessage = "${http_response["statusMessage"] ?? ""}";
        mpesaStage = advice == "reset" ? "reset" : "confirm";
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Confirmation Error"),
              content: Text(http_response["statusMessage"]),
              actions: <Widget>[
                // Offered on any undetected payment. Safaricom's advice still sets the
                // wording and the emphasis on the card, but the way out is never hidden.
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Globals.swatchColor),
                  child: const Text('Send a new request',
                      style: TextStyle(color: Colors.white)),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                    mpesaReset(invoice_id);
                  },
                ),
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });
    }
    else{
      setState(() {
        payment_status="Unpaid";
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Internet connection error"),
              content: Text("Check your internet connection"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });

    }
  }

  Future<void> freeLicenseConfirm( ) async {
    SchedulerBinding.instance!.addPostFrameCallback((_) async {
      await globals.showProgressDialogue(context, true);
    });
    String param="rid="+json.encode({
      "HTTP_USER_AGENT":"ANDROID",
      "act":"free_license",
      "imei":Globals.deviceid,
    });
    Map<String, String> headers = {"Content-Type": "application/x-www-form-urlencoded" };
    String url=Globals.server+"public/expert_call_stk_push.php";
    //print("$url --> $param");
    String response=await  httpCLient.postPage(url, param,headers);
    appLog("Response --> $response");
    // String response=await  httpCLient.postPage("https://www.google.com", param);
    Map<String, dynamic> http_response = _decodeJsonResponse(response);
    await globals.showProgressDialogue(context, false);

    if(http_response["status"] =="Ok") {
      //confirm_payment
      //await Globals.dbcon.updateRow_query( "UPDATE my_goal set status=?  where id= '${plan_id}' ",["1"]);

      //print("Here");
      //Navigator.of(context).pop();
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Confirmation success"),
              content: Text("Free license issued"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () async {
                    Navigator.pop(diagContext);
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },);
      });

    }
    else if(http_response["status"] =="Error") {
      setState(() {
        payment_status="Unpaid";
        if(http_response["statusMessage"]=="Free license not issued"){
          show_reset_invoice=true;
        }
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Confirmation Error"),
              content: Text(http_response["statusMessage"]),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });
    }
    else{
      setState(() {
        payment_status="Unpaid";
      });
      SchedulerBinding.instance!.addPostFrameCallback((_) {
        showDialog(
          context: context,
          builder: (BuildContext diagContext) {
            return AlertDialog(
              title: Text("Internet connection error"),
              content: Text("Check your internet connection"),
              actions: <Widget>[
                TextButton(child: Text('Ok'),
                  onPressed: () {
                    Navigator.of(diagContext).pop();
                  },
                ),
              ],
            );
          },);
      });

    }
  }
}

class Invoice{
  String id;
  String reservationid;
  String invoice_no;
  String dated;
  String currency;
  String amount_due;
  String status;
  String tourist;
  String invoiced_amount;
  String tax;
  String amount_paid;
  String payer_names;
  String date_paid;
  String method;
  Invoice({required this.id,required this.reservationid,required this.invoice_no,required this.dated,required this.currency,required this.amount_due,required this.status,required this.tourist,required this.invoiced_amount,required this.tax,required this.amount_paid,required this.payer_names,required this.date_paid,required this.method });
}