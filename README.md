# AI Fintech — Credit Scoring & Portfolio Risk Model

A MATLAB implementation of a complete **credit risk scoring and portfolio optimisation** system, augmented with advanced portfolio risk analytics including Monte Carlo VaR/CVaR and stress testing.

> **Course**: AI in Fintech (DataAI-Phi) — PhD CQF, Abdallah Abourahal
> **Author**: Joseph Srour
> **Version**: 2.0 — Enhanced Analytics Suite

---

## Overview

This project builds a credit scorecard from historical loan data and applies it to a real client portfolio to:

1. **Score** 20 clients on a 0–100 credit scale using Weight of Evidence logistic regression
2. **Validate** the model with AUC, Gini coefficient, KS statistic, and confusion matrix
3. **Select** an optimal portfolio using the Youden-index optimal cut-off score
4. **Price** each loan with a break-even minimum annual interest rate
5. **Classify** clients into risk tiers (Low / Medium / High / Very High)
6. **Quantify** portfolio credit risk via Monte Carlo VaR / CVaR (Gaussian copula)
7. **Stress-test** the portfolio under PD shock scenarios (×1.5, ×2.0, ×3.0)
8. **Export** all results to a structured Excel workbook and save figures as PNG

---

## Features

| Module | Description |
|--------|-------------|
| Scorecard Building | `creditscorecard` + `autobinning` + WOE logistic regression |
| Model Validation | AUC, Gini, KS statistic, confusion matrix, F1 score |
| Optimal Cut-Off | Youden index: OCO = argmax\[TPR(C) + TNR(C)\] |
| Interest Rate Pricing | Break-even rate: r = (PD × LGD) / (1 − PD) |
| Risk Tiering | Very High / High / Medium / Low risk classification |
| Monte Carlo VaR/CVaR | Gaussian copula with Basel II asset correlation |
| Stress Testing | PD shock scenarios with VaR impact analysis |
| Excel Export | 5-sheet workbook with all results |
| Figure Export | All plots saved as PNG to `Figures/` |

---

## Prerequisites

| Requirement | Version |
|-------------|---------|
| MATLAB | R2020a or later |
| Financial Toolbox | Required for `creditscorecard`, `autobinning`, etc. |
| Statistics and Machine Learning Toolbox | Required for `norminv`, `quantile` |

---

## Project Structure

```
ai-fintech-credit-scoring/
├── My Model/
│   ├── Project1_ScoringModel.m         # Main script — run this
│   └── DataProjScoreCard.xlsx          # Input data (historical + portfolio)
├── Dashboard_fixed.pbix                # Power BI risk dashboard
├── AI_Fintech_Final.pptx               # Course presentation slides
├── AI_Fintech_Project1_Scorecard_Report.pdf   # Formal project report
├── Joseph_Srour_Internship_Report_Ghazaly_Insurance_Group_REVISED.docx
├── README.md
│
│  ── Generated on first run ──
├── My Model/Results_CreditScoring.xlsx # 5-sheet results workbook
└── My Model/Figures/                   # All plots as PNG
    ├── WOE_Age.png
    ├── WOE_ResidentialStatus.png
    ├── WOE_EmploymentStatus.png
    ├── WOE_Income.png
    ├── ROC_Curve.png
    ├── Model_Diagnostics.png
    ├── Portfolio_Analytics.png
    ├── MC_Loss_Distribution.png
    └── Stress_Testing.png
```

---

## Getting Started

1. Open MATLAB and navigate to the `My Model/` folder:
   ```matlab
   cd('path/to/ai-fintech-credit-scoring/My Model')
   ```

2. Run the main script:
   ```matlab
   run('Project1_ScoringModel.m')
   ```

3. Results are printed to the Command Window, exported to `Results_CreditScoring.xlsx`, and all figures are saved to `Figures/`.

---

## Configuration

All tunable parameters are centralised in the `CFG` struct at the top of `Project1_ScoringModel.m`. No magic numbers elsewhere in the code.

| Parameter | Default | Description |
|-----------|---------|-------------|
| `CFG.LGD` | `0.40` | Loss Given Default (1 − 60% recovery rate) |
| `CFG.EAD` | `100000` | Exposure at Default per client ($) |
| `CFG.scoreRange` | `[0, 100]` | Credit score scale bounds |
| `CFG.confidenceLevel` | `0.95` | VaR / CVaR confidence level |
| `CFG.nMonteCarlo` | `100000` | Monte Carlo simulation paths |
| `CFG.assetCorrelation` | `0.15` | Basel II IRB intra-portfolio correlation (ρ) |
| `CFG.stressFactors` | `[1.5, 2.0, 3.0]` | PD stress multipliers |
| `CFG.exportResults` | `true` | Write results to Excel |
| `CFG.saveFigures` | `true` | Save figures as PNG |

---

## Methodology

### Part A — Credit Scorecard (Historical Data)

**Weight of Evidence (WOE)** binning is applied to each predictor, then a **logistic regression** is fit on the WOE values:

```
Score = b₀ + b₁×WOE₁ + b₂×WOE₂ + b₃×WOE₃ + b₄×WOE₄
```

The scorecard is rescaled to **[0, 100]** — higher score means lower default risk.

### Part B — Portfolio Application

**Optimal Cut-Off (OCO)** is found by maximising the Youden index:

```
OCO = argmax_C [ TPR(C) + TNR(C) ]
```

**Expected Loss** per client:

```
EL_i = PD_i × LGD × EAD
```

**Break-even interest rate** derived from the no-arbitrage condition:

```
(1 − PD_i)(1 + r_i)EAD + PD_i(1 − LGD)EAD = EAD
⟹  r_i = (PD_i × LGD) / (1 − PD_i)
```

### Part C — Advanced Model Diagnostics

| Metric | Formula |
|--------|---------|
| Gini Coefficient | 2 × AUC − 1 |
| KS Statistic | max(TPR − FPR) |
| F1 Score | 2TP / (2TP + FP + FN) |

### Part E — Monte Carlo Credit VaR / CVaR

Uses a **Gaussian copula** with Basel II asset correlation ρ = 0.15:

```
A_i = √ρ · Z + √(1−ρ) · εᵢ
Client i defaults  iff  A_i ≤ Φ⁻¹(PDᵢ)
```

- **Z ~ N(0,1)**: systematic (market) factor — common to all clients
- **εᵢ ~ N(0,1)**: idiosyncratic factor — independent per client

**VaR** = 95th percentile of simulated portfolio losses  
**CVaR** = mean of losses exceeding VaR (Expected Shortfall)  
**Economic Capital** = VaR − Expected Loss

### Part F — Stress Testing

Three PD shock scenarios (×1.5, ×2.0, ×3.0) are applied to the selected portfolio. For each scenario, both the analytical EL and the Monte Carlo VaR are recomputed.

---

## Output Files

| File | Content |
|------|---------|
| `Results_CreditScoring.xlsx` — Sheet 1 | Full portfolio with scores, PD, EL, risk tier |
| `Results_CreditScoring.xlsx` — Sheet 2 | Selected portfolio with pricing |
| `Results_CreditScoring.xlsx` — Sheet 3 | Model performance metrics |
| `Results_CreditScoring.xlsx` — Sheet 4 | Portfolio risk measures (EL, VaR, CVaR, Economic Capital) |
| `Results_CreditScoring.xlsx` — Sheet 5 | Stress test results |
| `Figures/ROC_Curve.png` | ROC curve |
| `Figures/WOE_*.png` | WOE bin plots per predictor |
| `Figures/Model_Diagnostics.png` | AUC, Gini, KS, Accuracy, Precision, F1 bar chart |
| `Figures/Portfolio_Analytics.png` | Score distribution, PD bars, risk tier pie chart |
| `Figures/MC_Loss_Distribution.png` | Monte Carlo loss histogram with VaR / CVaR |
| `Figures/Stress_Testing.png` | EL and VaR under stress scenarios |

---

## Model Performance Benchmarks

Industry standards for a credit scorecard:

| Metric | Weak | Acceptable | Strong |
|--------|------|------------|--------|
| AUC | < 0.60 | 0.60 – 0.75 | > 0.75 |
| Gini | < 0.20 | 0.20 – 0.50 | > 0.50 |
| KS Statistic | < 0.20 | 0.20 – 0.40 | > 0.40 |

---

## License

This project is submitted for academic purposes as part of the PhD CQF program in AI in Fintech.
