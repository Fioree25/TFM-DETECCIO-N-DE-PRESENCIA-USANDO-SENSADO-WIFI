%% ===== CSV GLOBAL para comparación de escenarios (Rx1) =====

clear; clc;

rootDir = "/home/fiorella/CAPTURAS17-12";

folders = [
    "Sin movimiento"
    "Pequeños movimientos"
    "Caminando"
    "2 personas"
];

rxSel = 1;
outRows = {};

for d = 1:numel(folders)
    inDir = fullfile(rootDir, folders(d));
    files = dir(fullfile(inDir, "*.csi"));

    for f = 1:numel(files)
        csiPath = fullfile(files(f).folder, files(f).name);
        [~, baseName, ~] = fileparts(csiPath);

        try
            before = who;
            uiopen(char(csiPath),1);
            after = who;

            newVars = setdiff(after,before);
            if any(strcmp(newVars,baseName))
                varName = baseName;
            else
                varName = newVars{end};
            end

            rxObj = evalin("base",varName);

            [amp, ph] = extract_amp_phase_Rx1(rxObj, rxSel);
            if isempty(amp) || isempty(ph)
                continue;
            end

            N = size(amp,1);
            K = size(amp,2);

            amp_norm = amp ./ mean(amp,1);

            MeanAmp_global = mean(amp,"all");
            StdAmp_global  = std(amp,0,"all");

            stdTime_norm = std(amp_norm,0,1);
            ActivityIndex = mean(stdTime_norm);

            varTime_norm = var(amp_norm,0,1);
            AmpVarTemporal_mean = mean(varTime_norm);

            PhaseStd_global = std(ph,0,"all");

            outRows(end+1,:) = {
                string(folders(d)), ...
                string(baseName), ...
                string(csiPath), ...
                N, K, ...
                MeanAmp_global, StdAmp_global, ...
                ActivityIndex, AmpVarTemporal_mean, ...
                PhaseStd_global ...
            };

        catch
        end
    end
end

T = cell2table(outRows,'VariableNames',{
    'Escenario','Archivo','Ruta','Frames','Subcarriers', ...
    'MeanAmp_global','StdAmp_global', ...
    'ActivityIndex','AmpVarTemporal_mean', ...
    'PhaseStd_global'
});

outPath = fullfile(rootDir,"csv_GLOBAL_Rx1.csv");
writetable(T,outPath);

function [amp, ph] = extract_amp_phase_Rx1(rxObj, rxSel)

amp = [];
ph  = [];

if iscell(rxObj)
    if isempty(rxObj), return; end

    if isstruct(rxObj{1}) && isfield(rxObj{1},"CSI") && isfield(rxObj{1}.CSI,"Mag")
        Mag0 = rxObj{1}.CSI.Mag;
        Ph0  = rxObj{1}.CSI.Phase;

        if ndims(Mag0)==2
            if isfield(rxObj{1}.CSI,"NumTones")
                K = rxObj{1}.CSI.NumTones;
                [a,b] = size(Mag0);
                if b==K
                    amp = Mag0; ph = Ph0; return;
                elseif a==K
                    amp = Mag0.'; ph = Ph0.'; return;
                end
            end

            if size(Mag0,1)>=size(Mag0,2)
                amp = Mag0; ph = Ph0;
            else
                amp = Mag0.'; ph = Ph0.';
            end
            return;
        end
    end

    N = numel(rxObj);
    Mag1 = rxObj{1}.CSI.Mag;
    if ndims(Mag1)<2, return; end

    K = size(Mag1,1);
    amp = nan(N,K);
    ph  = nan(N,K);

    for i=1:N
        Magi = rxObj{i}.CSI.Mag;
        Phi  = rxObj{i}.CSI.Phase;

        if ndims(Magi)==3
            r = min(rxSel,size(Magi,3));
            amp(i,:) = squeeze(Magi(:,1,r)).';
            ph(i,:)  = squeeze(Phi(:,1,r)).';
        else
            amp(i,:) = squeeze(Magi(:)).';
            ph(i,:)  = squeeze(Phi(:)).';
        end
    end

    good = all(~isnan(amp),2);
    amp = amp(good,:);
    ph  = ph(good,:);
end
end
