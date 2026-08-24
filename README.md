# Synthetic Face Dataset V2.0 - CSS Assignment

## Dataset Overview
This dataset was generated for a face authentication system proof-of-concept, containing synthetic face images of three identities used for training a two-class face recognition system.

### Dataset Statistics
- **Class A (Authenticated Users)**: Student1 + Student2 (2 identities)
- **Class B (Target Persona)**: Professor (1 identity)
- **Total Images**: 1,500 generated images (500 per identity)
- **Split**: 80% train, 10% validation, 10% test

| Split | Class A | Class B | Total |
|-------|---------|---------|-------|
| Train | 800     | 400     | 1,200 |
| Val   | 100     | 50      | 150   |
| Test  | 100     | 50      | 150   |

## Input Reference Images

### Class A (Student 1)
- **File**: `classA-1.png`
- **Description**: Reference image of Student 1 (team member)
- **Resolution**: Original input (resized to 512×512 for generation)

### Class A (Student 2)
- **File**: `classA-2.png` 
- **Description**: Reference image of Student 2 (team member)
- **Resolution**: Original input (resized to 512×512 for generation)

### Class B (Professor)
- **File**: `classB.jpg`
- **Description**: Reference image of the target professor
- **Resolution**: Original input (resized to 512×512 for generation)

## Generation Algorithm

### Image-to-Image Pipeline
- **Base Model**: Stable Diffusion v1.5 (`runwayml/stable-diffusion-v1-5`)
- **Pipeline**: `AutoPipelineForImage2Image` with DDIM scheduler
- **Device**: CUDA (GPU) with float16 precision
- **Safety Checker**: Disabled

### Generation Parameters
```python
# Base generation parameters
guidance_scale = 6.0
num_inference_steps = 20
negative_prompt = "cartoon, anime, 3d render, painting, kid, child, smooth plastic skin, distorted eyes, altered jawline, ugly, blur"
```
# Identity-specific strengths
Student1: base_strength = 0.20  (±0.02 variation)
Student2: base_strength = 0.20  (±0.02 variation)
Professor: base_strength = 0.25  (±0.02 variation)

### Prompts Used
Student Prompts:

"photograph of a 20 year old student, studio lighting, highly detailed eyes, 8k"

"photograph of a young man, warm tungsten lighting, indoor room, soft shadows"

"photograph of a 22 year old young man, direct sunlight, sharp focus, realistic skin"

"photograph of a young man wearing glasses, dim office fluorescent light, neutral expression"

"photograph of a 20 year old male, cool outdoor daylight, subtle shadows, realistic skin texture"

### Professor Prompts:

"photograph of a 50 year old professor, studio lighting, detailed skin texture, 8k"

"photograph of a man wearing glasses, warm tungsten indoor light, soft shadows, sharp focus"

"photograph of a 58 year old male professor, office background, dim fluorescent light"

"photograph of a man wearing glasses, direct sunlight, side lighting, neutral expression"

### Pre-Processing Variations
Before diffusion, each reference image undergoes geometric augmentation:

Scale Factor: Random uniform between 0.88 and 1.12

Rotation: Random between -8° and 8°

Translation: Random between -12 and 12 pixels

Background Fill: Using source image corner pixel color

### Augmentation Pipeline
After synthetic generation, conventional augmentations are applied to each image:

python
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

### Augmentation Details

| Augmentation	| Parameters|	Probability|
| -- | -- | --|
|Horizontal Flip|	-	|50%|
|Brightness/Contrast	|±20% each	|70%|
|Rotation|	±15°	|60%|
|Gaussian Noise|	Variance: 10-50	|40%|

### Dataset Structure
text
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
### File Naming Convention
Format: {identity}_{split}_{index:04d}.jpg

Example: Student1_train_0042.jpg, Professor_test_0018.jpg

### Data Generation Workflow
V1 Dataset: Initial generation (500 images per identity)

Student1 → Class A

Professor → Class B

V2 Dataset: Extended generation

Copied V1 images (Student1, Professor)

Generated new Student2 images

All identities → 500 images each

Splitting: 80/10/10 stratified by identity

Each identity appears in all splits

Classes aggregated after splitting

Augmentation: Applied during dataset creation

### Technical Requirements
Dependencies
python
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
Hardware Requirements
GPU: CUDA-compatible (recommended for generation)

RAM: 16GB minimum

Storage: ~1.5GB for full dataset

# Known Limitations
Identity Preservation: At strength=0.20-0.25, some identity features may be slightly altered

Background Variation: Limited to prompt-based changes

Expression Diversity: Limited variation in facial expressions

Age Variation: Prompts include age ranges but no specialized aging model

# Usage Notes
For Training
python
# Example training data loading
from torchvision import datasets, transforms

transform = transforms.Compose([
    transforms.Resize((224, 224)),
    transforms.ToTensor(),
    transforms.Normalize(mean=[0.485, 0.456, 0.406], 
                        std=[0.229, 0.224, 0.225])
])

dataset = datasets.ImageFolder('dataset_v2.0/train', transform=transform)
For Evaluation
Use the test split for final model evaluation

Consider class imbalance (Class A has 2× samples of Class B)

Recommended: Use class weights or balanced sampling

# Version History
Version	Date	Changes
v1.0-dataset	2026-08-24	Initial dataset release with 3 identities, 500 images each

# References
Rombach, R., et al. (2022). "High-Resolution Image Synthesis with Latent Diffusion Models." CVPR.

Stable Diffusion v1.5: https://huggingface.co/runwayml/stable-diffusion-v1-5

Buslaev, A., et al. (2020). "Albumentations: Fast and Flexible Image Augmentations." Information, 11(2).

# Ethical Considerations
This dataset is generated for educational purposes as part of a red-team security exercise. All synthetic faces are generated from reference images of consenting participants (students) and an academic professor. No real personal data is included beyond the reference images.
