import 'package:flutter/material.dart';

class EditTireScreen extends StatefulWidget {
  @override
  _EditTireScreenState createState() => _EditTireScreenState();
}

class _EditTireScreenState extends State<EditTireScreen> {
  int currentStep = 0;

  final _formKey1 = GlobalKey<FormState>();
  final _formKey2 = GlobalKey<FormState>();
  final _formKey3 = GlobalKey<FormState>();

  // Controllers
  TextEditingController tireSerialController = TextEditingController();
  TextEditingController brandController = TextEditingController();
  TextEditingController dateController = TextEditingController();

  TextEditingController purchaseCostController = TextEditingController();
  TextEditingController casingValueController = TextEditingController();
  TextEditingController fillCostController = TextEditingController();
  TextEditingController netCostController = TextEditingController();

  double netCost = 0;

  void calculateNetCost() {
    double a = double.tryParse(purchaseCostController.text) ?? 0;
    double b = double.tryParse(casingValueController.text) ?? 0;
    double c = double.tryParse(fillCostController.text) ?? 0;

    setState(() {
      netCost = a - b + c;
      netCostController.text = netCost.toStringAsFixed(2);
    });
  }

  // Check if serial number already exists
  bool _isDuplicateSerialNumber(String serialNumber) {
    // TODO: Implement actual check against database
    // For now, just return false (no duplicate check)
    final existingSerialNumbers = [
      'TIRE001',
      'TIRE002',
      'TIRE003',
    ]; // Mock data
    return existingSerialNumbers.contains(serialNumber.toUpperCase());
  }

  void nextStep() {
    if (currentStep < 3) {
      setState(() => currentStep++);
    }
  }

  void prevStep() {
    if (currentStep > 0) {
      setState(() => currentStep--);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Edit Tire"), leading: BackButton()),
      body: Column(
        children: [
          Stepper(
            currentStep: currentStep,
            onStepContinue: nextStep,
            onStepCancel: prevStep,
            controlsBuilder: (context, details) => SizedBox(),
            steps: [
              Step(
                title: Text("Identification"),
                isActive: currentStep >= 0,
                content: Form(
                  key: _formKey1,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: tireSerialController,
                        decoration: InputDecoration(
                          labelText: "Tire Serial Number",
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return "Required";
                          }
                          // Check for duplicate serial number
                          if (_isDuplicateSerialNumber(v.trim())) {
                            return "This serial number already exists";
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        controller: brandController,
                        decoration: InputDecoration(labelText: "Brand Number"),
                      ),
                      TextFormField(
                        controller: dateController,
                        decoration: InputDecoration(
                          labelText: "Registered Date",
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Step(
                title: Text("Description"),
                isActive: currentStep >= 1,
                content: Form(
                  key: _formKey2,
                  child: Column(
                    children: [
                      TextFormField(
                        decoration: InputDecoration(labelText: "Manufacturer"),
                      ),
                      TextFormField(
                        decoration: InputDecoration(labelText: "Tire Size"),
                      ),
                    ],
                  ),
                ),
              ),

              Step(
                title: Text("Tread Depth"),
                isActive: currentStep >= 2,
                content: Form(
                  key: _formKey3,
                  child: Column(
                    children: [
                      TextFormField(
                        decoration: InputDecoration(
                          labelText: "Original Tread",
                        ),
                      ),
                      TextFormField(
                        decoration: InputDecoration(labelText: "Remove At"),
                      ),
                    ],
                  ),
                ),
              ),

              Step(
                title: Text("Cost"),
                isActive: currentStep >= 3,
                content: Column(
                  children: [
                    TextField(
                      controller: purchaseCostController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "Purchase Cost (a)",
                      ),
                      onChanged: (_) => calculateNetCost(),
                    ),
                    TextField(
                      controller: casingValueController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: "Casing Value (b)",
                      ),
                      onChanged: (_) => calculateNetCost(),
                    ),
                    TextField(
                      controller: fillCostController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: "Fill Cost (c)"),
                      onChanged: (_) => calculateNetCost(),
                    ),
                    TextField(
                      controller: netCostController,
                      readOnly: true,
                      decoration: InputDecoration(labelText: "Net Cost"),
                    ),
                  ],
                ),
              ),
            ],
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (currentStep > 0)
                ElevatedButton(onPressed: prevStep, child: Text("Previous")),
              ElevatedButton(
                onPressed: currentStep == 3 ? () {} : nextStep,
                child: Text(currentStep == 3 ? "Submit" : "Next"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
