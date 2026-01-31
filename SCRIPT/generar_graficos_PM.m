%% ===== Procesar carpeta: "Pequeños movimientos" (PicoScenes CSI) =====
% Usa Rx1 como referencia para todas las comparaciones.
% Genera 4 gráficos por captura + un CSV-resumen por captura.

clear; clc;

inDir  = "/home/fiorella/CAPTURAS17-12/Pequeños movimientos";
outDir = fullfile(inDir, "Graficos-CSV");
if ~exist(outDir, "dir"), mkdir(outDir); end

files = dir(fullfile(inDir, "*.csi"));
fprintf("=== Procesando carpeta: %s (%d archivos) ===\n", inDir, numel(files));

% Parámetros gráficos
rxSel = 1;             % Rx elegido (1)
scList = [10 30 50];    % subportadoras (índices 1..K)
framePickPolicy = "middle";  % "first" | "middle" | "random"

for f = 1:numel(files)
    csiPath = fullfile(files(f).folder, files(f).name);
    [~, baseName, ~] = fileparts(csiPath);

    try
        % --- Parsear con uiopen (del toolbox PicoScenes) ---
        before = who; %#ok<NASGU>
        uiopen(char(csiPath), 1);   % esto crea variable en workspace con el nombre del archivo
        after = who;

        % Encontrar variable nueva (la que coincide con el baseName suele ser la correcta)
        newVars = setdiff(after, before);
        if any(strcmp(newVars, baseName))
            varName = baseName;
        else
            % fallback: elige la última que apareció
            varName = newVars{end};
        end

        rxObj = evalin("base", varName);

        % --- Extraer amp/ph como matrices (Nframes x Ksubc) para Rx1 ---
        [amp, ph] = extract_amp_phase_Rx1(rxObj, rxSel);

        % Validación básica
        if isempty(amp) || isempty(ph)
            warning("No se pudo extraer CSI de %s (amp/ph vacíos).", baseName);
            continue;
        end

        N = size(amp,1);
        K = size(amp,2);

        % Ajustar subportadoras si K < 50 (por si cambia NumTones)
        scUse = scList(scList <= K);
        if numel(scUse) < 1
            scUse = min(10, K);
        end

        % Frame a graficar
        switch framePickPolicy
            case "first"
                frameIdx = 1;
            case "random"
                frameIdx = randi(N);
            otherwise % "middle"
                frameIdx = max(1, round(N/2));
        end

        % --- 1) Heatmap amplitud ---
        fig = figure('Visible','off');
        imagesc(amp); axis xy; colorbar;
        xlabel("Subcarrier Index"); ylabel("Frame Index");
        title(" Heatmap Amplitud CSI (Rx1)");
        exportgraphics(fig, fullfile(outDir, baseName + "_AMP_heatmap.png"), "Resolution", 300);
        close(fig);

        % --- 2) Heatmap fase ---
        fig = figure('Visible','off');
        imagesc(ph); axis xy; colorbar;
        xlabel("Subcarrier Index"); ylabel("Frame Index");
        title("Heatmaps de fase del CSI");
        exportgraphics(fig, fullfile(outDir, baseName + "_PHASE_heatmap.png"), "Resolution", 300);
        close(fig);

        % --- 3) Subportadoras vs tiempo ---
        fig = figure('Visible','off');
        hold on;
        for s = 1:numel(scUse)
            plot(amp(:, scUse(s)));
        end
        hold off;
        xlabel("Frame Index"); ylabel("Magnitude");
        legend("SC " + string(scUse), "Location", "best");
        title("Evolución temporal de subportadoras seleccionadas");
        exportgraphics(fig, fullfile(outDir, baseName + "_SC_time.png"), "Resolution", 300);
        close(fig);

        % --- 4) Un frame concreto (magnitud vs subportadora) ---
        fig = figure('Visible','off');
        plot(amp(frameIdx, :));
        xlabel("Subcarrier Index"); ylabel("Magnitude");
        title(sprintf("Respuesta en frecuencia de una trama individual - Frame %d", frameIdx));
        exportgraphics(fig, fullfile(outDir, baseName + sprintf("_FRAME_%d.png", frameIdx)), "Resolution", 300);
        close(fig);

        % --- CSV resumen  ---
        % Métricas simples:
        %  - meanAmp por subportadora
        %  - stdAmp por subportadora
        %  - activityIndex: std temporal promedio (cuánto “se mueve” la señal)
        meanMag = mean(amp, 1);
        stdMag  = std(amp, 0, 1);
        activityIndex = mean(std(amp, 0, 1)); %#ok<NASGU>

        T = table((1:K).', meanMag(:), stdMag(:), ...
            'VariableNames', {'Subcarrier','MeanMag','StdMag'});

        writetable(T, fullfile(outDir, baseName + "_summary.csv"));

        fprintf("OK (%d/%d): %s | Frames=%d, Subc=%d\n", f, numel(files), baseName, N, K);

    catch ME
        fprintf(2, "ERROR (%d/%d): %s\n  -> %s\n", f, numel(files), baseName, ME.message);
    end
end

fprintf("=== Listo. Figuras y CSV en: %s ===\n", outDir);

%% ===== FUNCIONES=====
function [amp, ph] = extract_amp_phase_Rx1(rxObj, rxSel)
% Devuelve amp y ph como matrices Nframes x Ksubcarriers para Rx=rxSel.
% Soporta:
%  A) bundle: rxObj{1}.CSI.Mag = [N x K] o [K x N] (se intenta detectar)
%  B) frame-by-frame: rxObj es cell Nx1 y cada frame tiene Mag [K x 1 x Nr]

    amp = [];
    ph  = [];

    % Caso: rxObj es cell (muy típico)
    if iscell(rxObj)
        if isempty(rxObj), return; end

        % Intento 1: bundle directo (rxObj{1}.CSI.Mag 2D)
        if isstruct(rxObj{1}) && isfield(rxObj{1}, "CSI") && isfield(rxObj{1}.CSI, "Mag")
            Mag0 = rxObj{1}.CSI.Mag;
            Ph0  = rxObj{1}.CSI.Phase;

            if ndims(Mag0) == 2
                % Puede venir como [N x K] o [K x N]. Detectamos mirando NumTones si existe.
                if isfield(rxObj{1}.CSI, "NumTones")
                    K = rxObj{1}.CSI.NumTones;
                    [a,b] = size(Mag0);
                    if b == K
                        amp = Mag0; ph = Ph0;
                        return;
                    elseif a == K
                        amp = Mag0.'; ph = Ph0.';
                        return;
                    end
                end

                % Si no hay NumTones, asumimos que filas=frames si hay muchas filas
                if size(Mag0,1) >= size(Mag0,2)
                    amp = Mag0; ph = Ph0;
                else
                    amp = Mag0.'; ph = Ph0.';
                end
                return;
            end
        end

        % Intento 2: frame-by-frame (cada celda es un frame con CSI 3D)
        % Estructura esperada:
        %   rxObj{i}.CSI.Mag : [K x 1 x Nr]  (o parecido)
        N = numel(rxObj);
        if ~isstruct(rxObj{1}) || ~isfield(rxObj{1}, "CSI") || ~isfield(rxObj{1}.CSI, "Mag")
            return;
        end

        Mag1 = rxObj{1}.CSI.Mag;
        Ph1  = rxObj{1}.CSI.Phase;

        if ndims(Mag1) < 2
            return;
        end

        % Asumimos K = size(Mag1,1)
        K = size(Mag1,1);
        amp = zeros(N, K);
        ph  = zeros(N, K);

        for i = 1:N
            Magi = rxObj{i}.CSI.Mag;
            Phi  = rxObj{i}.CSI.Phase;

            % Si viene [K x 1 x Nr], elegimos rxSel
            if ndims(Magi) == 3
                rxMax = size(Magi, 3);
                r = min(rxSel, rxMax);
                amp(i,:) = squeeze(Magi(:,1,r)).';
                ph(i,:)  = squeeze(Phi(:,1,r)).';
            elseif ndims(Magi) == 2
                % Si por alguna razón ya es 2D, tratamos como [K x 1] o [1 x K]
                if size(Magi,1) == K
                    amp(i,:) = Magi(:,1).';
                    ph(i,:)  = Phi(:,1).';
                else
                    amp(i,:) = Magi(1,:);
                    ph(i,:)  = Phi(1,:);
                end
            else
                % N-D raro: intentamos aplastar a vector K
                v = squeeze(Magi);
                v = v(:);
                if numel(v) >= K
                    amp(i,:) = v(1:K).';
                end
                v2 = squeeze(Phi); v2 = v2(:);
                if numel(v2) >= K
                    ph(i,:) = v2(1:K).';
                end
            end
        end

        return;
    end

    % Si no es cell, intentamos tratarlo como struct directo
    if isstruct(rxObj) && isfield(rxObj, "CSI") && isfield(rxObj.CSI, "Mag")
        Mag = rxObj.CSI.Mag;
        Ph  = rxObj.CSI.Phase;
        if ndims(Mag) == 2
            amp = Mag; ph = Ph;
        end
    end
end
