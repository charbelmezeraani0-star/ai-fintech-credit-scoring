%% =====================================================================
%  PROJECT 1: PORTFOLIO OPTIMISATION AND INTEREST RATE PRICING
%             VIA CREDIT SCORING MODEL — ENHANCED ANALYTICS SUITE
%
%  Course  : AI in Fintech (DataAI-Phi) - PhD CQF, Abdallah Abourahal
%  Author  : Joseph Srour
%  Version : 2.0
%
%  NEW in v2.0:
%    - Centralised CFG configuration block (no more magic numbers)
%    - Advanced model diagnostics: Gini, KS, confusion matrix, F1 score
%    - Portfolio risk tiering and concentration analysis
%    - Monte Carlo credit VaR / CVaR (Gaussian copula, Basel II correlation)
%    - Stress testing under shocked PD scenarios
%    - Automatic export of all results to multi-sheet Excel workbook
%    - All figures saved as PNG to Figures/ folder
%
%  MATLAB Financial Toolbox functions used:
%    creditscorecard, autobinning, bininfo, plotbins,
%    fitmodel, displaypoints, score, probdefault,
%    formatpoints, validatemodel
% =====================================================================

clear; clc; close all;
rng(42);  % fix random seed for reproducibility

%% =====================================================================
%  CONFIGURATION — change parameters here, not scattered in the code
% =====================================================================
CFG.fileName         = 'DataProjScoreCard.xlsx';
CFG.scoreRange       = [0, 100];         % [worst best] credit score bounds
CFG.LGD              = 0.40;             % Loss Given Default (1 - 60% recovery)
CFG.EAD              = 100000;           % Exposure at Default per client ($)
CFG.confidenceLevel  = 0.95;             % VaR / CVaR confidence level
CFG.nMonteCarlo      = 100000;           % Monte Carlo simulation paths
CFG.assetCorrelation = 0.15;             % Basel II IRB intra-portfolio correlation
CFG.stressFactors    = [1.5, 2.0, 3.0]; % PD stress multipliers
CFG.exportResults    = true;             % write results to Excel
CFG.outputFile       = 'Results_CreditScoring.xlsx';
CFG.saveFigures      = true;             % save all figures as PNG
CFG.figuresFolder    = 'Figures';

if CFG.saveFigures && ~exist(CFG.figuresFolder, 'dir')
    mkdir(CFG.figuresFolder);
end

%% =====================================================================
%  0. LOAD DATA
% =====================================================================
HistoricalData      = readtable(CFG.fileName, 'Sheet', 'HistoricalData');
ActualPortfolioData = readtable(CFG.fileName, 'Sheet', 'ActualPortfolioData');

HistoricalData = HistoricalData(:, ...
    {'Age','ResidentialStatus','EmploymentStatus','Income','Default'});
HistoricalData.ResidentialStatus = categorical(HistoricalData.ResidentialStatus);
HistoricalData.EmploymentStatus  = categorical(HistoricalData.EmploymentStatus);

ActualPortfolioData = ActualPortfolioData(1:20, ...
    {'ID','Age','ResidentialStatus','EmploymentStatus','Income'});
ActualPortfolioData.ResidentialStatus = categorical(ActualPortfolioData.ResidentialStatus);
ActualPortfolioData.EmploymentStatus  = categorical(ActualPortfolioData.EmploymentStatus);

nClients = height(ActualPortfolioData);
nTotal   = height(HistoricalData);
nBad     = sum(HistoricalData.Default == 1);
nGood    = nTotal - nBad;
fprintf('Loaded %d historical records (%d bad, %d good) | %d portfolio clients\n', ...
    nTotal, nBad, nGood, nClients);

%% =====================================================================
%  PART A — BUILD THE SCORING MODEL (Historical Data)
% =====================================================================

%% A.1 Create scorecard object
sc = creditscorecard(HistoricalData, 'ResponseVar', 'Default', 'GoodLabel', 0);

%% A.2 Auto-bin all predictors
sc = autobinning(sc);

%% A.3 Display WOE for each predictor and save bin plots
predictors = {'Age','ResidentialStatus','EmploymentStatus','Income'};
for k = 1:numel(predictors)
    fprintf('\n=== Bin info: %s ===\n', predictors{k});
    bi = bininfo(sc, predictors{k});
    disp(bi);
    plotbins(sc, predictors{k});
    figWOE = gcf;
    title(sprintf('WOE Bins — %s', predictors{k}), 'FontSize', 14, 'FontWeight', 'bold');
    if CFG.saveFigures
        saveas(figWOE, fullfile(CFG.figuresFolder, sprintf('WOE_%s.png', predictors{k})));
    end
end

%% A.4 Fit logistic regression on WOE: S = b0 + b1*WOE1 + b2*WOE2 + ...
sc = fitmodel(sc);

%% A.5 Display unscaled points per predictor/bin
[UnscaledPoints, MinUnscaledScore, MaxUnscaledScore] = displaypoints(sc);
fprintf('\n=== Unscaled Points ===\n');
disp(UnscaledPoints);
fprintf('Min unscaled = %.4f | Max unscaled = %.4f\n', MinUnscaledScore, MaxUnscaledScore);

%% =====================================================================
%  PART B — APPLY MODEL TO PORTFOLIO (Actual Portfolio Data)
% =====================================================================

%% B.1 Scale scorecard to [0, 100] and score the 20 clients
sc = formatpoints(sc, 'WorstAndBestScores', CFG.scoreRange);
PortfolioScores = score(sc, ActualPortfolioData);

fprintf('\n=== Portfolio Scores (0 - 100) ===\n');
disp(table(ActualPortfolioData.ID, PortfolioScores, 'VariableNames', {'ClientID','Score'}));

%% B.2 ROC curve and model validation
[Stats, T] = validatemodel(sc, 'Plot', 'ROC');
figROC = gcf;
title('ROC Curve — Credit Scoring Model', 'FontSize', 14, 'FontWeight', 'bold');
xlabel('False Positive Rate (1 - Specificity)', 'FontSize', 12);
ylabel('True Positive Rate (Sensitivity)', 'FontSize', 12);
grid on;
if CFG.saveFigures, saveas(figROC, fullfile(CFG.figuresFolder, 'ROC_Curve.png')); end

fprintf('\n=== Validation Stats ===\n');
disp(Stats);
AUC = Stats.Value(strcmp(Stats.Measure, 'Area under ROC curve'));
fprintf('AUC = %.4f\n', AUC);

%% B.3 Probability of Default for all portfolio clients
PortfolioPD = probdefault(sc, ActualPortfolioData);
fprintf('\n=== Portfolio Probability of Default ===\n');
disp(table(ActualPortfolioData.ID, PortfolioScores, PortfolioPD, ...
    'VariableNames', {'ClientID','Score','PD'}));

%% B.4 Find Optimal Cut-Off Score (OCO) via Youden index
%   OCO = argmax [ TPR(C) + TNR(C) ]
scoreCol = T{:,1};
TPR      = T.Sensitivity;
FPR      = T.FalseAlarm;
TNR      = 1 - FPR;
[~, idxOpt] = max(TPR + TNR);
OptimalScore = scoreCol(idxOpt);

fprintf('\n=== Optimal Cut-Off Score (OCO) ===\n');
fprintf('OCO = %.4f | TPR = %.4f | FPR = %.4f | TNR = %.4f\n', ...
    OptimalScore, TPR(idxOpt), FPR(idxOpt), TNR(idxOpt));

%% B.5 Select optimal portfolio and compute Expected Loss
%   EL_i = PD_i * LGD * EAD
selected      = PortfolioScores >= OptimalScore;
SelectedID    = ActualPortfolioData.ID(selected);
SelectedScore = PortfolioScores(selected);
SelectedPD    = PortfolioPD(selected);
SelectedEL    = SelectedPD .* CFG.LGD .* CFG.EAD;
EL_Portfolio  = sum(SelectedEL);
nSel          = sum(selected);

fprintf('\n=== Optimal Portfolio (%d / %d clients selected) ===\n', nSel, nClients);
disp(table(SelectedID, SelectedScore, SelectedPD, SelectedEL, ...
    'VariableNames', {'ClientID','Score','PD','ExpectedLoss_USD'}));
fprintf('Total Portfolio Expected Loss: $%.2f\n', EL_Portfolio);

%% B.6 Minimum annual interest rate — break-even pricing
%   (1-PD_i)*(1+r_i)*EAD + PD_i*(1-LGD)*EAD = EAD
%   => r_i = (PD_i * LGD) / (1 - PD_i)
MinInterestRate = (SelectedPD .* CFG.LGD) ./ (1 - SelectedPD);

fprintf('\n=== Minimum Annual Interest Rate per Selected Client ===\n');
disp(table(SelectedID, SelectedPD, MinInterestRate, MinInterestRate*100, ...
    'VariableNames', {'ClientID','PD','MinRate','MinRate_Percent'}));

%% =====================================================================
%  PART C — ADVANCED MODEL DIAGNOSTICS
% =====================================================================

fprintf('\n=== Advanced Model Diagnostics ===\n');

Gini = 2 * AUC - 1;
KS   = max(TPR - FPR);

% Confusion matrix at OCO (estimated from historical population)
TP = round(TPR(idxOpt) * nBad);
FN = nBad - TP;
FP = round(FPR(idxOpt) * nGood);
TN = nGood - FP;

Accuracy  = (TP + TN) / nTotal;
Precision = TP / max(TP + FP, 1);
F1Score   = 2 * TP / max(2*TP + FP + FN, 1);

fprintf('AUC              : %.4f\n', AUC);
fprintf('Gini Coefficient : %.4f  (industry target > 0.40)\n', Gini);
fprintf('KS Statistic     : %.4f  (industry target > 0.30)\n', KS);
fprintf('\nConfusion Matrix at OCO (score = %.2f):\n', OptimalScore);
fprintf('                 Pred. Default  Pred. Survival\n');
fprintf('Actual Default   TP = %-8d FN = %d\n', TP, FN);
fprintf('Actual Survival  FP = %-8d TN = %d\n', FP, TN);
fprintf('Accuracy  = %.4f | Precision = %.4f | F1 Score = %.4f\n', ...
    Accuracy, Precision, F1Score);

% Performance metrics bar chart
figDiag = figure('Name', 'Model Diagnostics', 'Position', [50 50 750 430]);
metricVals  = [AUC, Gini, KS, Accuracy, Precision, F1Score];
metricNames = {'AUC','Gini','KS','Accuracy','Precision','F1 Score'};
b = bar(metricVals, 'FaceColor', 'flat');
b.CData = repmat([0.18 0.42 0.78], 6, 1);
set(gca, 'XTickLabel', metricNames, 'XTickLabelRotation', 25, 'FontSize', 11);
ylim([0, 1.18]); ylabel('Score'); grid on;
title('Credit Model — Key Performance Metrics', 'FontSize', 14, 'FontWeight', 'bold');
for i = 1:6
    text(i, metricVals(i) + 0.04, sprintf('%.3f', metricVals(i)), ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 11);
end
if CFG.saveFigures, saveas(figDiag, fullfile(CFG.figuresFolder, 'Model_Diagnostics.png')); end

%% =====================================================================
%  PART D — PORTFOLIO RISK ANALYTICS
% =====================================================================

fprintf('\n=== Portfolio Risk Analytics ===\n');

% Risk tier classification for all 20 clients
RiskTier = strings(nClients, 1);
for i = 1:nClients
    s = PortfolioScores(i);
    if s >= 70,      RiskTier(i) = "Low Risk";
    elseif s >= 50,  RiskTier(i) = "Medium Risk";
    elseif s >= 30,  RiskTier(i) = "High Risk";
    else,            RiskTier(i) = "Very High Risk";
    end
end

AllEL = PortfolioPD .* CFG.LGD .* CFG.EAD;
FullPortfolioTable = table(ActualPortfolioData.ID, PortfolioScores, PortfolioPD, ...
    AllEL, RiskTier, ...
    'VariableNames', {'ClientID','Score','PD','ExpectedLoss_USD','RiskTier'});
fprintf('\nFull Portfolio Risk Classification:\n');
disp(FullPortfolioTable);

% Tier concentration summary
[uniqueTiers, ~, tierIdx] = unique(RiskTier);
TierCounts = accumarray(tierIdx, 1);
TierEL     = accumarray(tierIdx, AllEL);
fprintf('\nRisk Tier Summary:\n');
disp(table(uniqueTiers, TierCounts, TierEL, ...
    'VariableNames', {'Tier','ClientCount','TotalExpectedLoss_USD'}));

% Portfolio analytics figure (3 panels)
figPort = figure('Name', 'Portfolio Analytics', 'Position', [50 50 1200 420]);

subplot(1, 3, 1);
histogram(PortfolioScores, 8, 'FaceColor', [0.18 0.60 0.38], 'EdgeColor', 'w');
xline(OptimalScore, 'r--', 'LineWidth', 2, 'Label', sprintf('OCO = %.1f', OptimalScore));
xlabel('Credit Score (0-100)'); ylabel('Client Count'); grid on;
title('Score Distribution — All Clients', 'FontWeight', 'bold');

subplot(1, 3, 2);
barh(1:nClients, PortfolioPD * 100, 'FaceColor', [0.78 0.18 0.18]);
xlabel('PD (%)'); ylabel('Client Index'); grid on;
title('Probability of Default per Client', 'FontWeight', 'bold');

subplot(1, 3, 3);
pie(TierCounts, cellstr(uniqueTiers));
title('Portfolio Risk Tier Concentration', 'FontWeight', 'bold');

if CFG.saveFigures, saveas(figPort, fullfile(CFG.figuresFolder, 'Portfolio_Analytics.png')); end

%% =====================================================================
%  PART E — MONTE CARLO CREDIT VaR / CVaR (Gaussian Copula)
%
%  Basel II asset correlation model:
%    A_i = sqrt(rho)*Z + sqrt(1-rho)*eps_i
%    Client i defaults if  A_i <= Phi^{-1}(PD_i)
%    Z ~ N(0,1) : systematic (market) factor (common to all clients)
%    eps_i ~ N(0,1) : idiosyncratic factor
% =====================================================================

fprintf('\n=== Monte Carlo Portfolio Risk ===\n');
fprintf('Paths = %d | Confidence = %.0f%% | Asset Correlation rho = %.2f\n', ...
    CFG.nMonteCarlo, CFG.confidenceLevel*100, CFG.assetCorrelation);

rho        = CFG.assetCorrelation;
thresholds = norminv(SelectedPD);       % Phi^{-1}(PD) for each selected client

% Vectorised simulation — (nMC x nSel) asset returns
Z        = randn(CFG.nMonteCarlo, 1);
Eps      = randn(CFG.nMonteCarlo, nSel);
A        = sqrt(rho) .* Z + sqrt(1 - rho) .* Eps;
Defaults = double(A <= repmat(thresholds', CFG.nMonteCarlo, 1));
PortfolioLosses = Defaults * (CFG.LGD * CFG.EAD * ones(nSel, 1));

VaR       = quantile(PortfolioLosses, CFG.confidenceLevel);
CVaR      = mean(PortfolioLosses(PortfolioLosses >= VaR));
EL_MC     = mean(PortfolioLosses);
EconCap   = VaR - EL_MC;

fprintf('Expected Loss (MC)         : $%12.2f\n', EL_MC);
fprintf('Value-at-Risk  (%.0f%%)       : $%12.2f\n', CFG.confidenceLevel*100, VaR);
fprintf('CVaR / ES      (%.0f%%)       : $%12.2f\n', CFG.confidenceLevel*100, CVaR);
fprintf('Economic Capital (VaR - EL): $%12.2f\n', EconCap);

figMC = figure('Name', 'MC Loss Distribution', 'Position', [50 50 820 500]);
histogram(PortfolioLosses / 1e3, 60, ...
    'FaceColor', [0.28 0.50 0.80], 'EdgeColor', 'none', 'Normalization', 'probability');
hold on;
xline(VaR  / 1e3, 'r-',  'LineWidth', 2.5, ...
    'Label', sprintf('VaR %.0f%% = $%.0fK', CFG.confidenceLevel*100, VaR/1e3));
xline(CVaR / 1e3, 'm--', 'LineWidth', 2, ...
    'Label', sprintf('CVaR = $%.0fK', CVaR/1e3));
xline(EL_MC / 1e3,'g--', 'LineWidth', 2, ...
    'Label', sprintf('EL = $%.0fK', EL_MC/1e3));
xlabel('Portfolio Loss ($000s)'); ylabel('Probability'); grid on;
title(sprintf('Monte Carlo Credit Loss Distribution  (\\rho = %.2f)', rho), ...
    'FontSize', 13, 'FontWeight', 'bold');
legend('Location', 'northeast');
if CFG.saveFigures, saveas(figMC, fullfile(CFG.figuresFolder, 'MC_Loss_Distribution.png')); end

%% =====================================================================
%  PART F — STRESS TESTING
% =====================================================================

fprintf('\n=== Stress Testing (PD shock scenarios) ===\n');

nStress     = numel(CFG.stressFactors);
allFactors  = [1.0, CFG.stressFactors];
nAll        = numel(allFactors);
StressEL    = zeros(nAll, 1);
StressVaR   = zeros(nAll, 1);
StressEL(1) = EL_Portfolio;
StressVaR(1) = VaR;

nMC_s = 50000;   % reduced paths for speed across multiple scenarios
Z_s   = randn(nMC_s, 1);
Eps_s = randn(nMC_s, nSel);

for s = 1:nStress
    f           = CFG.stressFactors(s);
    StressedPD  = min(SelectedPD * f, 1);
    StressEL(s+1) = sum(StressedPD .* CFG.LGD .* CFG.EAD);

    thr_s    = norminv(StressedPD);
    A_s      = sqrt(rho) .* Z_s + sqrt(1 - rho) .* Eps_s;
    Defs_s   = double(A_s <= repmat(thr_s', nMC_s, 1));
    Losses_s = Defs_s * (CFG.LGD * CFG.EAD * ones(nSel, 1));
    StressVaR(s+1) = quantile(Losses_s, CFG.confidenceLevel);

    fprintf('Stress x%.1f : EL = $%.2f | VaR %.0f%% = $%.2f\n', ...
        f, StressEL(s+1), CFG.confidenceLevel*100, StressVaR(s+1));
end

StressTable = table(allFactors', StressEL, StressVaR, ...
    'VariableNames', {'StressFactor','ExpectedLoss_USD','VaR_95_USD'});
fprintf('\nStress Test Summary:\n');
disp(StressTable);

scenLabels = [{'Base'}, arrayfun(@(f) sprintf('x%.1f', f), ...
    CFG.stressFactors, 'UniformOutput', false)];

figStress = figure('Name', 'Stress Testing', 'Position', [50 50 900 420]);

subplot(1, 2, 1);
bar(StressEL / 1e3, 'FaceColor', [0.82 0.38 0.18]);
set(gca, 'XTickLabel', scenLabels, 'FontSize', 11);
ylabel('Expected Loss ($000s)'); grid on;
title('Expected Loss Under Stress', 'FontWeight', 'bold');
for i = 1:nAll
    text(i, StressEL(i)/1e3 + 0.3, sprintf('$%.1fK', StressEL(i)/1e3), ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9);
end

subplot(1, 2, 2);
bar(StressVaR / 1e3, 'FaceColor', [0.42 0.18 0.62]);
set(gca, 'XTickLabel', scenLabels, 'FontSize', 11);
ylabel('VaR 95% ($000s)'); grid on;
title('VaR (95%) Under Stress', 'FontWeight', 'bold');
for i = 1:nAll
    text(i, StressVaR(i)/1e3 + 0.3, sprintf('$%.1fK', StressVaR(i)/1e3), ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 9);
end

if CFG.saveFigures, saveas(figStress, fullfile(CFG.figuresFolder, 'Stress_Testing.png')); end

%% =====================================================================
%  PART G — EXPORT ALL RESULTS TO EXCEL
% =====================================================================

if CFG.exportResults
    fprintf('\nExporting results to %s ...\n', CFG.outputFile);

    writetable(FullPortfolioTable, CFG.outputFile, 'Sheet', '1_FullPortfolio');

    FinalPricingTable = table(SelectedID, SelectedScore, SelectedPD, ...
        SelectedEL, MinInterestRate, MinInterestRate*100, ...
        'VariableNames', {'ClientID','Score','PD','ExpectedLoss_USD','MinRate','MinRate_Pct'});
    writetable(FinalPricingTable, CFG.outputFile, 'Sheet', '2_SelectedPortfolio');

    writetable(table( ...
        {'AUC';'Gini Coefficient';'KS Statistic';'Accuracy';'Precision';'F1 Score';'Optimal Cut-Off'}, ...
        [AUC; Gini; KS; Accuracy; Precision; F1Score; OptimalScore], ...
        'VariableNames', {'Metric','Value'}), ...
        CFG.outputFile, 'Sheet', '3_ModelMetrics');

    writetable(table( ...
        {'EL Analytical';'EL Monte Carlo';'VaR 95%';'CVaR 95%';'Economic Capital'}, ...
        [EL_Portfolio; EL_MC; VaR; CVaR; EconCap], ...
        'VariableNames', {'Measure','Value_USD'}), ...
        CFG.outputFile, 'Sheet', '4_PortfolioRisk');

    writetable(StressTable, CFG.outputFile, 'Sheet', '5_StressTest');

    fprintf('Export complete — 5 sheets written.\n');
end

%% =====================================================================
%  FINAL SUMMARY
% =====================================================================
div = repmat('=', 1, 62);
fprintf('\n%s\n  CREDIT SCORING MODEL v2.0 — RESULTS SUMMARY\n%s\n', div, div);
fprintf('  Historical Records         : %d  (%d bad / %d good)\n', nTotal, nBad, nGood);
fprintf('  Portfolio Clients          : %d\n', nClients);
fprintf('%s\n  MODEL PERFORMANCE\n', div);
fprintf('    AUC                      : %.4f\n', AUC);
fprintf('    Gini Coefficient         : %.4f\n', Gini);
fprintf('    KS Statistic             : %.4f\n', KS);
fprintf('    F1 Score                 : %.4f\n', F1Score);
fprintf('    Optimal Cut-Off Score    : %.4f\n', OptimalScore);
fprintf('%s\n  PORTFOLIO SELECTION\n', div);
fprintf('    Clients Selected         : %d / %d\n', nSel, nClients);
fprintf('    Expected Loss            : $%.2f\n', EL_Portfolio);
fprintf('%s\n  PORTFOLIO RISK  (Monte Carlo, rho = %.2f)\n', div, rho);
fprintf('    Expected Loss  (MC)      : $%.2f\n', EL_MC);
fprintf('    Value-at-Risk  (%.0f%%)    : $%.2f\n', CFG.confidenceLevel*100, VaR);
fprintf('    CVaR / ES      (%.0f%%)    : $%.2f\n', CFG.confidenceLevel*100, CVaR);
fprintf('    Economic Capital         : $%.2f\n', EconCap);
fprintf('%s\n\n', div);
