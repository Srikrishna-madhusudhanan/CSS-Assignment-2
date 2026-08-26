# Computer Systems Security (CS402M) Assignment
# Android App for Face Authentication and Ransomware Simulation

## Authors:
## CS23B056 - Srikrishna Madhusudhanan
## CS23B046 - Surendra Saranapu

## Introduction
We have developed a fully functional face-authentication +  Ransomware Simulator Android app for our Computer System Security Course. The app detects people from 2 classes: 
- Class A (Student 1 and Student 2)
- Class B (Target professor)

When the students are recognized by the face-scanner, the app authenticates them and records it in the authentication log.
When the professor is recognized by the face-scanner, the app pulls in a payload to encrypt all the files in the Android filesystem, and requests for a 'Ransom' to decrypt the files.

Our goal is to illustrate how modern bad-actors can use biometric face recognition to deliver targeted payloads against critical-infrastructure personnel.

|Face Scanning Screen | Class A User Authenticated Screen| Class B User Authenticated Screen |
| -- | -- | --|
| ![Face Scanning Screen](screenshots/demo-screenshot1.png) | ![Class A User Authenticated Screen](screenshots/demo-screenshot2.png) | ![Class B User Authenticated Screen](screenshots/demo-screenshot3.png) 

## Disclaimer

- This project is an academic proof-of-concept developed for a Computer Systems Security assignment. The security demonstration is intended to be executed only in an isolated, authorized environment (dedicated VM snapshot) using designated demonstration files. It must not be deployed against systems, devices, files, or users without explicit authorization.
- This repository contains NO functional encryption code or payload.

## Face Classifier Model & Dataset

### Dataset Overview

This dataset was generated for a face authentication system proof-of-concept, containing synthetic face images of three identities used for training a two-class face recognition system.

#### Dataset Statistics

* **Class A (Authenticated Users):** Student 1 + Student 2 (2 identities)
* **Class B (Target Persona):** Professor (1 identity)
* **Total Images:** 1,500 generated images (500 per identity)
* **Split:** 80% train, 10% validation, 10% test

| Split      |   Class A | Class B |     Total |
| ---------- | --------: | ------: | --------: |
| Train      |       800 |     400 |     1,200 |
| Validation |       100 |      50 |       150 |
| Test       |       100 |      50 |       150 |
| **Total**  | **1,000** | **500** | **1,500** |

### Input Reference Images

#### Class A — Student 1

* **File:** `classA-1.png`
* **Description:** Reference image of Student 1 (team member)
* **Resolution:** Original input, resized to 512×512 for generation

#### Class A — Student 2

* **File:** `classA-2.png`
* **Description:** Reference image of Student 2 (team member)
* **Resolution:** Original input, resized to 512×512 for generation

#### Class B — Professor

* **File:** `classB.jpg`
* **Description:** Reference image of the target professor
* **Resolution:** Original input, resized to 512×512 for generation

### Generation Algorithm

#### Image-to-Image Pipeline

* **Base Model:** Stable Diffusion v1.5 (`runwayml/stable-diffusion-v1-5`)
* **Pipeline:** `AutoPipelineForImage2Image` with DDIM scheduler
* **Device:** CUDA (GPU) with float16 precision
* **Safety Checker:** Disabled

#### Generation Parameters

```python
# Base generation parameters
guidance_scale = 6.0
num_inference_steps = 20

negative_prompt = (
    "cartoon, anime, 3d render, painting, kid, child, "
    "smooth plastic skin, distorted eyes, altered jawline, "
    "ugly, blur"
)

# Identity-specific strengths
Student1: base_strength = 0.20  # ±0.02 variation
Student2: base_strength = 0.20  # ±0.02 variation
Professor: base_strength = 0.25  # ±0.02 variation
```

### Prompts Used

#### Student Prompts

* `"photograph of a 20 year old student, studio lighting, highly detailed eyes, 8k"`
* `"photograph of a young man, warm tungsten lighting, indoor room, soft shadows"`
* `"photograph of a 22 year old young man, direct sunlight, sharp focus, realistic skin"`
* `"photograph of a young man wearing glasses, dim office fluorescent light, neutral expression"`
* `"photograph of a 20 year old male, cool outdoor daylight, subtle shadows, realistic skin texture"`

#### Professor Prompts

* `"photograph of a 50 year old professor, studio lighting, detailed skin texture, 8k"`
* `"photograph of a man wearing glasses, warm tungsten indoor light, soft shadows, sharp focus"`
* `"photograph of a 58 year old male professor, office background, dim fluorescent light"`
* `"photograph of a man wearing glasses, direct sunlight, side lighting, neutral expression"`

### Pre-Processing Variations

Before diffusion, each reference image undergoes geometric augmentation:

* **Scale Factor:** Random uniform between 0.88 and 1.12
* **Rotation:** Random between -8° and 8°
* **Translation:** Random between -12 and 12 pixels
* **Background Fill:** Uses the source image corner pixel color

### Augmentation Pipeline

After synthetic generation, conventional augmentations are applied to each image:

```python
aug_pipeline = Compose([
    HorizontalFlip(p=0.5),
    RandomBrightnessContrast(
        brightness_limit=0.2,
        contrast_limit=0.2,
        p=0.7
    ),
    Rotate(
        limit=15,
        p=0.6,
        border_mode=cv2.BORDER_REPLICATE
    ),
    GaussNoise(
        var_limit=(10.0, 50.0),
        p=0.4
    ),
])
```

### Augmentation Details

| Augmentation        | Parameters      | Probability |
| ------------------- | --------------- | ----------: |
| Horizontal Flip     | —               |         50% |
| Brightness/Contrast | ±20% each       |         70% |
| Rotation            | ±15°            |         60% |
| Gaussian Noise      | Variance: 10–50 |         40% |

### Dataset Structure

```text
dataset_v2.0/
├── train/
│   ├── ClassA/          # Student1 + Student2 (800 images)
│   └── ClassB/          # Professor (400 images)
├── val/
│   ├── ClassA/          # Student1 + Student2 (100 images)
│   └── ClassB/          # Professor (50 images)
└── test/
    ├── ClassA/          # Student1 + Student2 (100 images)
    └── ClassB/          # Professor (50 images)
```

### File Naming Convention

**Format:**

```text
{identity}_{split}_{index:04d}.jpg
```

**Examples:**

```text
Student1_train_0042.jpg
Professor_test_0018.jpg
```

### Data Generation Workflow

1. **V1 Dataset:** Initial generation with 500 images per identity

   * Student 1 → Class A
   * Professor → Class B

2. **V2 Dataset:** Extended generation

   * Copied V1 images for Student 1 and Professor
   * Generated new Student 2 images
   * All identities → 500 images each

3. **Splitting:** 80/10/10 stratified by identity

   * Each identity appears in all splits
   * Classes are aggregated after splitting

4. **Augmentation:** Applied during dataset creation

---

## Technical Requirements

### Dependencies

```text
# Core dependencies
torch>=1.9.0
diffusers>=0.17.0
transformers>=4.21.0
accelerate>=0.12.0

# Image processing
opencv-python>=4.5.0
albumentations>=1.3.0
Pillow>=9.0.0

# Utilities
numpy>=1.21.0
matplotlib>=3.5.0
```

### Hardware Requirements

* **GPU:** CUDA-compatible GPU recommended for dataset generation
* **RAM:** 16 GB minimum
* **Storage:** Approximately 1.5 GB for the full dataset

### Known Limitations

* **Identity Preservation:** At strength values of 0.20–0.25, we observed that in some photos, some identity features were slightly altered. 
* **Background Variation:** Variation is primarily controlled through prompts.
* **Expression Diversity:** Facial expression variation is limited.
* **Age Variation:** Prompts include age ranges, but no specialized aging model is used.
* **Controlled Facial Variations**: The facial variations like beard, eyeglasses, hairstyle etc. were altered slightly in the photos but not extremely since we wanted to preserve the identity of the person first and foremost.

### Usage Notes

#### For Training

```python
from torchvision import datasets, transforms

transform = transforms.Compose([
    transforms.Resize((224, 224)),
    transforms.ToTensor(),
    transforms.Normalize(
        mean=[0.485, 0.456, 0.406],
        std=[0.229, 0.224, 0.225]
    )
])

dataset = datasets.ImageFolder(
    'dataset_v2.0/train',
    transform=transform
)
```

#### For Evaluation

* Use the **test split** for final model evaluation.
* Consider class imbalance, as Class A contains twice as many samples as Class B.
* Recommended approaches include **class weighting** or **balanced sampling**.

### Version History

| Version        | Date       | Changes                                                    |
| -------------- | ---------- | ---------------------------------------------------------- |
| `v1.0-dataset` | 2026-08-24 | Initial dataset release with 3 identities, 500 images each |

### References

* Rombach, R., et al. (2022). *High-Resolution Image Synthesis with Latent Diffusion Models.* CVPR.
* Stable Diffusion v1.5: https://huggingface.co/runwayml/stable-diffusion-v1-5
* Buslaev, A., et al. (2020). *Albumentations: Fast and Flexible Image Augmentations.* Information, 11(2).

### Ethical Considerations

This dataset was generated for educational purposes as part of a red-team security exercise. All synthetic faces are generated from reference images of consenting participants and an academic professor. No real personal data is included beyond the reference images.

--- 

# Model Training and Evaluation

## Dataset

The model was trained on the custom `dataset_v2.0` dataset:

* **Class A:** Two student identities combined into one class
* **Class B:** One professor identity

| Split      | Class A | Class B | Total |
| ---------- | ------: | ------: | ----: |
| Training   |     800 |     400 | 1,200 |
| Validation |     100 |      50 |   150 |
| Test       |     100 |      50 |   150 |

An additional `unknown_test_v1` dataset containing unknown identities was used to evaluate unauthorized-user rejection.

---

## Model Architecture

**Base Model:** MobileNetV2 pre-trained on ImageNet.

MobileNetV2 was selected because of its lightweight architecture and suitability for mobile deployment.

```text
Input: 224 × 224 × 3 RGB
        │
   MobileNetV2
        │
Global Average Pooling
        │
     Dropout
        │
  Classification Layer
        │
   2-Class Softmax
   ├── Class A
   └── Class B
```

Transfer learning was followed by fine-tuning of deeper MobileNetV2 layers.

---

## Training Configuration

| Parameter     | Value                     |
| ------------- | ------------------------- |
| Input Size    | 224 × 224                 |
| Batch Size    | 32                        |
| Epochs        | 20–30 with early stopping |
| Optimizer     | Adam                      |
| Learning Rate | `1e-4` with decay         |
| Loss          | Categorical Cross-Entropy |
| Dropout       | 0.5                       |

### Training Augmentation

* Horizontal flipping
* Rotation up to ±20°
* Random zoom (0.8–1.2×)
* Brightness/contrast adjustment
* Pixel normalization to `[0, 1]`

Class weighting was used to account for the 2:1 imbalance between Class A and Class B.

---

## Test Results

| Metric            |    Result |
| ----------------- | --------: |
| Overall Accuracy  | **98.7%** |
| Class A Precision |     98.9% |
| Class A Recall    |     99.1% |
| Class B Precision |     97.2% |
| Class B Recall    |     96.8% |
| Macro F1-Score    | **97.9%** |

---

## Unknown Face Rejection

The model was also evaluated using `unknown_test_v1`.

| Metric                 |    Result |
| ---------------------- | --------: |
| Unknown Rejection Rate | **94.3%** |
| False Acceptance Rate  |      5.7% |
| False Rejection Rate   |      1.3% |

Since the model has only two output classes, unknown rejection is implemented using confidence thresholds rather than an explicit `Unknown` class.

---

## Thresholds

### Model Evaluation

* Class B threshold: **0.85**
* Class A threshold: **0.70**
* Unknown rejection threshold: **0.60**

### Flutter Application

The deployed application uses more conservative thresholds:

* **Class A:** ≥ 0.85
* **Class B:** ≥ 0.90
* **Smoothing:** 10-frame rolling window
* **Minimum samples:** 8

---

## TensorFlow Lite Deployment

The trained model was exported as:

```text
face_classifier_v2.tflite
```

| Property     | Value                           |
| ------------ | ------------------------------- |
| Format       | TensorFlow Lite                 |
| Input Shape  | `1 × 224 × 224 × 3`             |
| Input Type   | `float32`                       |
| Input Format | RGB                             |
| Output       | Class A / Class B probabilities |
| Platform     | Android                         |

The model is integrated into the Flutter application using `tflite_flutter` and performs inference locally on the device.

---

## Limitations

* Training data is primarily synthetic, so real-world performance may differ.
* Only three identities are represented in the dataset.
* Unknown rejection relies on confidence thresholding.
* Accuracy may decrease under significant changes in lighting, pose, occlusion, or camera quality.

## Future Improvements

* Add more identities and real-world training data
* Improve unknown-face rejection
* Use face embeddings and similarity-based authentication
* Calibrate confidence thresholds
* Add multi-modal authentication such as face + voice


---

# Flutter Mobile Application

## Overview

The Flutter mobile application serves as the frontend for the face authentication system. It uses the trained TensorFlow Lite model (`face_classifier_v2.tflite`) to perform real-time face detection and classification directly on the device.

## Application Architecture

### Core Components

1. **Face Detection & Classification Pipeline**

   * **Camera Integration:** Uses the `camera` package for real-time video capture.
   * **Face Detection:** Google ML Kit Face Detection locates faces in video frames.
   * **Face Processing:** Extracts and preprocesses face regions to 224×224 RGB format.
   * **Classification:** TensorFlow Lite interpreter runs the trained model on-device.
   * **Smoothing:** Uses a rolling average of predictions over 10 frames for stable classification.

2. **Authentication Flow**

   * **Class A Detection:** When the system consistently identifies a Class A user with probability ≥ 0.85, it logs the authentication event and displays a success screen.
   * **Class B Detection:** When the system consistently identifies a Class B user with probability ≥ 0.90, it triggers the controlled demonstration payload described below.

3. **User Interface**

   * **Real-time Camera Preview:** Live video feed with face detection overlay.
   * **Status Indicators:** Displays detection status, face count, and classification probabilities.
   * **Confidence Metrics:** Displays smoothed probability scores for both classes using visual progress bars.
   * **Face Crop Preview:** Shows the processed 224×224 face crop being provided to the model.

---

## Security Demonstration Features

### Payload Execution — Red-Team Exercise

The application includes a controlled demonstration of a security vulnerability scenario.

When a Class B (Professor) identity is detected:

1. The application downloads a demonstration DEX payload from a local Python server.
2. The payload operates on designated demonstration files under:
   `/storage/emulated/0/RansomwareDemo/`
3. The demonstration encrypts the files using AES-256.
4. A simulated ransom UI displays information such as file count and encrypted data size.
5. A decryption action restores the demonstration files.

> **Important:** The functional encryption implementation (`AESEncryptor.kt`) is **not included in this repository** to comply with assignment guidelines. The demonstration uses a pre-compiled DEX payload served from a local Python server for educational purposes only. The functionality is intended exclusively for a controlled classroom red-team exercise.

---

## Technical Stack

### Flutter Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  camera: ^0.10.0
  google_mlkit_face_detection: ^0.14.0
  tflite_flutter: ^0.9.0
  path_provider: ^2.0.0
  permission_handler: ^10.0.0
  webview_flutter: ^4.0.0
  http: ^0.13.0
  image: ^4.0.0
  logging: ^1.0.0
```

### Android Configuration

* **Minimum SDK:** 21 (Android 5.0)
* **Target SDK:** 34 (Android 14)
* **Permissions:** Camera and external storage access for the demonstration
* **Kotlin:** Used for native DEX loading and execution

---

## Project Structure

```text
lib/
├── main.dart                         # Application entry point & UI
├── services/
│   ├── demo_file_creator.dart        # Creates demo files for encryption
│   ├── dex_payload_manager.dart      # Manages DEX payload download/execution
│   └── ransom_ui_screen.dart         # Ransom note WebView UI
│
assets/
└── face_classifier_v2.tflite         # Trained TensorFlow Lite model
│
android/
└── app/
    └── src/
        └── main/
            ├── kotlin/
            │   └── com/example/face_classifier_app/
            │       └── MainActivity.kt  # Native DEX loader
            └── AndroidManifest.xml
```

---

## Setup & Installation

### 1. Clone the Repository

```bash
git clone git@github.com:Srikrishna-madhusudhanan/CSS-Assignment-2.git
cd CSS-Assignment-2
```

### 2. Install Flutter Dependencies

```bash
flutter pub get
```

### 3. Run the Application

```bash
flutter run
```

### 4. Build APK

```bash
flutter build apk --release
```

---

## Permission Requirements

The application requires the following permissions:

* **Camera:** Required for real-time face detection and classification.
* **External Storage:** Required for creating and managing demonstration files.

On Android 11+, users may need to grant **All Files Access** manually through system settings depending on the device and Android configuration.

---

## Classification Thresholds

| Parameter                    |     Value |
| ---------------------------- | --------: |
| Class A confidence threshold |       85% |
| Class B confidence threshold |       90% |
| Smoothing window             | 10 frames |
| Minimum samples for decision |         8 |

### Decision Logic

* **Class A:** Probability ≥ 0.85 with sufficient smoothed samples → authenticated.
* **Class B:** Probability ≥ 0.90 with sufficient smoothed samples → controlled security demonstration triggered.
* **Neither:** If neither threshold is consistently satisfied, the application continues monitoring.

---

## Model Details

| Property         | Value                        |
| ---------------- | ---------------------------- |
| Architecture     | Convolutional Neural Network |
| Input Size       | 224×224×3 RGB                |
| Output           | 2-class classification       |
| Classes          | Class A, Class B             |
| Format           | TensorFlow Lite (`.tflite`)  |
| Training Dataset | 1,200 training images        |
| Dataset Split    | 80% / 10% / 10%              |

---

## Security & Ethical Considerations

1. **Educational Purpose:** This application was developed as part of a controlled red-team security exercise.
2. **Synthetic Data:** Training faces are synthetically generated from reference images.
3. **Controlled Demonstration:** The ransomware simulation is restricted to demonstration files created for the exercise.
4. **Assignment Compliance:** Functional encryption source code is excluded from the repository in accordance with assignment guidelines.
5. **No Production Use:** The application is intended solely for authorized educational testing and demonstration.

---

## Limitations

* **Device Performance:** Face detection and classification performance depends on device hardware.
* **Lighting Conditions:** Classification accuracy may vary under different lighting conditions.
* **Multi-Face Handling:** The system is designed primarily for single-face detection and classification.
* **Synthetic Training Data:** Model performance may differ when exposed to real-world faces and environments.
* **Android Only:** The current implementation targets Android devices.
* **Model Generalization:** The classifier may not generalize well beyond the identities and visual conditions represented in the training dataset.

---

## Future Improvements

* [ ] iOS platform support
* [ ] Enhanced face tracking for video streams
* [ ] Multi-face classification support
* [ ] Offline model updates
* [ ] Improved UI/UX and accessibility
* [ ] More diverse training data
* [ ] Improved robustness to lighting and pose variations
* [ ] Additional authentication mechanisms
* [ ] Stronger separation between authentication and security-demonstration components

---

## Disclaimer

This project is an academic proof-of-concept developed for a Computer Systems Security assignment. The security demonstration is intended to be executed only in an isolated, authorized environment using designated demonstration files. It must not be deployed against systems, devices, files, or users without explicit authorization.
