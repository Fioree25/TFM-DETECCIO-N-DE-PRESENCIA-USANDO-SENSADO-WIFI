%% ===== comparar_csv_global_barras.m =====
% Lee el CSV global (CSV_GLOBAL_Rx1.csv) y genera comparativas por escenario:
%  1) Barras: ActivityIndex medio por escenario (con desviación típica)
%  2) Boxplot de ActivityIndex por escenario

clear; clc;

csvPath = "/home/fiorella/CAPTURAS17-12/csv_GLOBAL_Rx1.csv";
if ~isfile(csvPath)
    error("No existe el CSV en: %s", csvPath);
end

T = readtable(csvPath);

req = ["Escenario","Archivo","ActivityIndex"];
for r = req
    if ~any(strcmp(T.Properties.VariableNames, r))
        error("Falta la columna '%s' en el CSV. Columnas actuales: %s", r, strjoin(string(T.Properties.VariableNames), ", "));
    end
end

order = ["Sin movimiento","Pequeños movimientos","Caminando","2 personas"];
T.EscenarioCat = categorical(string(T.Escenario), order, 'Ordinal', true);

if any(isundefined(T.EscenarioCat))
    warning("Hay filas con nombres de escenario que no coinciden con el orden definido:");
    disp(unique(string(T.Escenario(isundefined(T.EscenarioCat)))));
end

outDir = fullfile(fileparts(char(csvPath)), "comparativas_Rx1_barras");
if ~exist(outDir, "dir"), mkdir(outDir); end

cats = categories(T.EscenarioCat);

[meanAI, stdAI, nAI] = mean_std_by_group(T, "ActivityIndex");
save_bar_with_error(cats, meanAI, stdAI, nAI, ...
    "ActivityIndex (mean±std)", "Comparativa por escenario: ActivityIndex", ...
    fullfile(outDir, "bar_ActivityIndex.png"));

if any(strcmp(T.Properties.VariableNames, "MeanTemporalStd"))
    [meanMTS, stdMTS, nMTS] = mean_std_by_group(T, "MeanTemporalStd");
    save_bar_with_error(cats, meanMTS, stdMTS, nMTS, ...
        "MeanTemporalStd (mean±std)", "Comparativa por escenario: MeanTemporalStd", ...
        fullfile(outDir, "bar_MeanTemporalStd.png"));
else
    mtsCol = "";
    if any(strcmp(T.Properties.VariableNames, "TemporalStd"))
        mtsCol = "TemporalStd";
    elseif any(strcmp(T.Properties.VariableNames, "MeanStdMag"))
        mtsCol = "MeanStdMag";
    elseif any(strcmp(T.Properties.VariableNames, "StdMagAll"))
        mtsCol = "StdMagAll";
    end
    if mtsCol ~= ""
        [meanMTS, stdMTS, nMTS] = mean_std_by_group(T, mtsCol);
        save_bar_with_error(cats, meanMTS, stdMTS, nMTS, ...
            mtsCol + " (mean±std)", "Comparativa por escenario: " + mtsCol, ...
            fullfile(outDir, "bar_" + mtsCol + ".png"));
    end
end

magCol = "";
if any(strcmp(T.Properties.VariableNames, "MeanMagAll"))
    magCol = "MeanMagAll";
elseif any(strcmp(T.Properties.VariableNames, "MeanMag"))
    magCol = "MeanMag";
elseif any(strcmp(T.Properties.VariableNames, "AmpMeanAll"))
    magCol = "AmpMeanAll";
elseif any(strcmp(T.Properties.VariableNames, "MeanAmpAll"))
    magCol = "MeanAmpAll";
end

if magCol ~= ""
    [meanMM, stdMM, nMM] = mean_std_by_group(T, magCol);
    save_bar_with_error(cats, meanMM, stdMM, nMM, ...
        magCol + " (mean±std)", "Comparativa por escenario: " + magCol, ...
        fullfile(outDir, "bar_" + magCol + ".png"));
end

try
    fig = figure('Visible','off');
    boxplot(T.ActivityIndex, T.EscenarioCat);
    xlabel("Escenario"); ylabel("ActivityIndex");
    title("Distribución de ActivityIndex por escenario");
    grid on;
    exportgraphics(fig, fullfile(outDir, "box_ActivityIndex.png"), "Resolution", 300);
    close(fig);
catch
end

fprintf("Listo. Comparativas guardadas en: %s\n", outDir);

function [m, s, n] = mean_std_by_group(T, colName)
    cats = categories(T.EscenarioCat);
    m = nan(numel(cats),1);
    s = nan(numel(cats),1);
    n = zeros(numel(cats),1);

    x = T.(colName);
    if ~isnumeric(x)
        x = double(x);
    end

    for i = 1:numel(cats)
        idx = (T.EscenarioCat == cats{i});
        xi = x(idx);
        xi = xi(~isnan(xi));

        n(i) = numel(xi);
        if n(i) == 0
            m(i) = NaN; s(i) = NaN;
        elseif n(i) == 1
            m(i) = xi(1); s(i) = 0;
        else
            m(i) = mean(xi);
            s(i) = std(xi);
        end
    end
end

function save_bar_with_error(cats, m, s, n, ylab, ttl, outPng)
    fig = figure('Visible','off');
    bar(m);
    hold on;
    errorbar(1:numel(m), m, s, 'k.', 'LineWidth', 1);
    hold off;

    set(gca, 'XTick', 1:numel(cats), 'XTickLabel', cats);
    xtickangle(20);
    ylabel(ylab);
    title(ttl);
    grid on;

    yTop = max(m + s);
    if isnan(yTop) || yTop == 0
        yTop = 1;
    end
    ylim([0, yTop * 1.25]);

    for i = 1:numel(m)
        if ~isnan(m(i))
            text(i, m(i) + s(i) + 0.03*yTop, sprintf("n=%d", n(i)), ...
                'HorizontalAlignment', 'center', 'FontSize', 9);
        end
    end

    exportgraphics(fig, outPng, "Resolution", 300);
    close(fig);
end
