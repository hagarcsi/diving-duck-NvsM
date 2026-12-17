 % read the data from the excel file and geet kinematics


function [Res1, ResBp1, ResAmp1] = HemiduckM_V2()

FR = 250; % filming rate, fps
FN = ['20210920duck10.csv' 
'20210920duck04.csv' 
'20210920duck11.csv' 
'20211112duck16.csv' 
'20211112duck02.csv' 
'20211112duck18.csv' 
'20211112duck12.csv' 
'20210920duck02.csv' 
'20211112duck17.csv' 
'20211112duck19.csv' 
'20211112duck23.csv' 
'20210920duck12.csv' 
'20211112duck21.csv' 
'20210920duck8b.csv' 
'20211112duck05.csv' 
'20211112duck03.csv'
'20210920duck03.csv'
];



% Names = ['Janken'
%          'Reif'
%          'Reif'
%          'Janken'
%          'Rafi'
%          'Reif'
%          'Reif'
%          'Janken'
%          'Janken'
%          'Rafi'
%          'Rif Raf'
%          'Rif Raf'
%          'Forfera'
%          'Rif Raf'
%          'Forfera'
%          'Forfera'
%          'Rif Raf'
%          'Rafi'
%          'Forfera'
%         ];

% frame 1 - duck eye seen, frame 2 - foot stroke start, frame 3 - foot
% stroke finish
frms = [128 148
151	174
104	134
85	110
119	142
118	141
68	93
167	185
100	127
95	115
59	83
55	76
57	79
54	76
64	83
93 111
106	124
];     
%[start data, start stroke, end stroke]   

% direction of the duck + = right ;  - = left
flg = [1
-1
-1
1
-1
-1
1
1
1
-1
1
-1
1
-1
1
-1
1
]; 

freq = [2.873563218
2.873563218
3.246753247
3.333333333
3.472222222
3.571428571
3.571428571
3.086419753
3.333333333
3.623188406
3.846153846
3.787878788
4.385964912
4.098360656
4.237288136
4.166666667
5.319148936
];
%for fool stroke
FS = [87
87
77
75
72
70
70
81
75
69
65
66
57
61
59
60
47
];


for i=1:17  %19 movies
  
    A = xlsread(FN(i,:));
    if flg(i,1)<0   % wrong swimming direction & right foot
        for j=1:3:22
        A(:,j) = A(:,j).*flg(i,1);
        A(:,j+1) = A(:,j+1).*flg(i,1);
        % simming direction > X(+) right foot
        end
    elseif flg(i,1)>0  %Right swimming direction & left foot
        for j=1:3:22
        %A(:,j) = A(:,j).*flg(i,1);
        A(:,j+1) = -A(:,j+1);
        % simming direction > X(+) right foot
        end
    end
     span(:,1:3) = A(:,16:18)-A(:,22:24);
    a = duckattack2(A(:,13:24), FR);
   % Ldir = Incidence(a);
    %[CL, CD] = GetCoefM(a(:,1));
    takestnum = frms(i,2)- frms(i,1) + 1;
    timenorm = linspace(0, 1,takestnum);
    tstroke = takestnum./250;
    fullcycle = FS(i,1)./250;

if i == 14
    start2 = mean(A(frms(i,1):frms(i,1)+1,4:6));
    end2 = mean(A(frms(i,2)-1:frms(i,2),4:6));
else
    start2 = mean(A(frms(i,1):frms(i,1)+1,7:9));
    end2 = mean(A(frms(i,2)-1:frms(i,2),7:9));
end   
    distans2(1,1:3) = end2-start2;
    dx = abs(distans2(1,1));
    dy = abs(distans2(1,2));
    dz = abs(distans2(1,3));
    deghor = rad2deg(atan2(dy,dx));
    deglat = rad2deg(atan2(dz,dx));

    [r,c] = size(A);  % the number of Rows (r)  and Columns (c) in A
    Bl = A(:,4:6) - A(:,7:9); %body lenght vector,    maybey i could do just mean?
    Bl(:,4) = sqrt(Bl(:,1).^2+Bl(:,2).^2+Bl(:,3).^2);   %body lenght scalar
    %Farea = 0.00148766;
    

    for j = 1:3
        Bl(:,4+j) = Bl(:,j)./Bl(:,4);   % conversion to a unit vector ×•×§×˜×•×¨ ×™×—×™×“×”, ×¨×§ ×›×™×•×•×?
    end

    bl(1,1) = nanmean(Bl(:,4));    %×?×?×•×¦×¢ ×?×•×¨×? ×”×‘×¨×•×•×– ×‘×¡×§×?×?×¨
    bl(1,2:4) = nanmean(Bl(:,5:7));  %×?×?×•×¦×¢ ×•×§×˜×•×¨ ×™×—×™×“×” 3 ×?×?×•×¦×¢×™×? ×?×¤×™ ×”×¦×™×¨×™×?
    bl(1,5) = bl(1,1).*bl(1,2);     %×?×?×•×¦×¢ ×”×•×§×˜×•×¨×™ ×©×? ×?×•×¨×? ×’×•×£ ×”×‘×¨×•×•×– ×?×¦×™×¨ X
    bl(1,6) = bl(1,1).*bl(1,3);      %×?×?×•×¦×¢ ×”×•×§×˜×•×¨×™ ×©×? ×?×•×¨×? ×’×•×£ ×”×‘×¨×•×•×– ×?×¦×™×¨ Y
    bl(1,7) = bl(1,1).*bl(1,4); %×?×?×•×¦×¢ ×”×•×§×˜×•×¨×™ ×©×? ×?×•×¨×? ×’×•×£ ×”×‘×¨×•×•×– ×?×¦×™×¨ Z
    %so our Body Center point will be correlated to the axes center

    % to calculate the Str number
    Amp(1,1) = min(A(:,21));    
    Amp(1,2) = max(A(:,21));
    Amp(1,3) = Amp(1,2) - Amp(1,1);   %×”×?×¨×—×§ ×¢×? ×¦×™×¨ Z ×©×? × ×§×•×“×” 7, ×?×”×?×§×¡×™×?×•×? ×?×?×™× ×™×?×•×?

    for k = 1:r  %×?×?×•×¨×? ×›×? ×?×¡×¤×¨ ×”×©×•×¨×•×ª
        Bl(k, 8:10) = A(k, 7:9) + (bl(1, 5:7) ./ 2);      % ×?×¦×™×?×ª × ×§×•×“×ª ×”×?×?×¦×¢ ×?×¤×™ ×?×¤×™ ×”×‘×¡×™×¡ ×–× ×‘, ×”×•×¡×¤×ª ×?×—×¦×™×ª ×?×?×?×•×¦×¢ ×”×•×§×˜×•×¨×™ ×?×©×•×¨×” 104
        Bl(k, 11:13) = A(k, 4:6) - (bl(1, 5:7) ./ 2);
    
        if and(isnan(A(k,7)) < 1,isnan(A(k,4)))   % no neck but tail
            A(k,25:27) = Bl(k, 8:10);
        elseif and(isnan(A(k,7)), isnan(A(k,4)) < 1) % no tail but neck
            A(k,25:27) = Bl(k, 11:13);
        elseif and(isnan(A(k,7)) < 1,isnan(A(k,4)) < 1)  % both
            A(k,25:27) = (A(k,4:6) + A(k,7:9))./2;
        end
    end

    

    V7 = velocity(A(:, 19:21), FR);                    % relative to water
    V7 = V7(:, 1:3);
    V7(:,4) = sqrt(V7(:,1).^2 + V7(:,2).^2 + V7(:,3).^2);

    
    V = velocity(A(:, 25:27), FR);   % calculate velocity by numerical derivative
    chord = A(:,13:15) - A(:,19:21);    %×?×¨×—×§ ×•×§×˜×•×¨×™ ×;×™×? 5 ×?-7
    chord(:,4) =  sqrt(chord(:,1).^2+chord(:,3).^2);     %×?×¨×—×§ ×¡×§×?×¨×™ ×‘×™×? 5 ×?-7
    chord(:,5:7) = [chord(:,1)./chord(:,4), chord(:,2)./chord(:,4), chord(:,3)./chord(:,4)];
    Cf(:,1:3) = A(:, 19:21) + (chord(:,1:3)./3) ;  % Cf = foot center power

        CfBC(:, 1:3) = Cf(:,1:3) -  A(:,25:27);    % CfBC = foot center of force relative to the body center
        TMT(:,1:3)= A(:,13:15)-A(:,10:12);
        % fining the angle from the body center to the tip of digit 3
        CP(:,1:3) = A(:,19:21)-A(:,25:27);
        CP(:,4) = rad2deg(atan(CP(:,3)./CP(:,1)));
         TMT(:,4) = sqrt(TMT(:,1).^2+TMT(:,2).^2+TMT(:,3).^2);
         TMT(:,5:7) = TMT(:,1:3)./TMT(:,4);  % unit vetor of the TMT

        Vf = velocity(CfBC,FR);  %foot velocity by 2/3 reative to water
        Af = velocity(Vf,FR); % foot acceleration
        BoL(1,1:3) = bl(1,2:4)./sqrt(bl(1,2).^2+bl(1,3).^2+bl(1,4).^2);
for k=1:r
        Wa(k,1) = acos(dot(BoL(1,1:3),TMT(k,1:3))./sqrt(TMT(k,1).^2+TMT(k,2).^2+TMT(k,3).^2));
        Wa(k,2) = acos(dot([BoL(1,1) BoL(1,3)],[TMT(k,1) TMT(k,3)])./(sqrt(BoL(1,1).^2+BoL(1,3).^2).*(sqrt(TMT(k,1).^2 + TMT(k,3).^2))));
        Wa(k,3) = CP(k,4);
end

        for d = 2:r
            W(d-1, 1:3) = CfBC(d, 1:3) - CfBC(d-1, 1:3);
            WF(d-1,1) = sqrt(W(d-1,1).^2 + W(d-1,2).^2 + W(d-1,3).^2);
        end
        WBCF = WF;

    for j = 1:3:22       %×”×•×¨×“×” ×?×”× ×ª×•× ×™×? ×?×ª ×?×¨×›×– ×”×’×•×£ ×?×§×‘×?×ª ×”× ×ª×•× ×™×? ×?×¤×™ ×”×’×•×£
        BC(:, j:j+2) = (A(:,j:j+2) - A(:,25:27));     %× ×ª×•× ×™×? ×?×™×—×¡ ×?×’×•×£
        for k=1:r

        AA(k,j:j+2) = A(k,j:j+2)- Cf(frms(i,1) + 2, 1:3);  %data relative to the position of the foot at stroke initiation????
         %Cf(frms(i,1) +2, 1:3);
        end
    end
    V7 = velocity(A(:, 19:21), FR);                    % relative to water
    V7 = V7(:, 1:3);
    V7(:,4) = sqrt(V7(:,1).^2 + V7(:,2).^2 + V7(:,3).^2);
    Cf(:,1:3) = Cf(:,1:3)- Cf(frms(i,1) + 2, 1:3);
%     % finding the AoA by assuming no Y motion of the foot   
    Vf(:,4) = sqrt(Vf(:,1).^2+Vf(:,2).^2+Vf(:,3).^2); 
    Vf(:,5:7) = [Vf(:,1)./Vf(:,4), Vf(:,2)./Vf(:,4), Vf(:,3)./Vf(:,4)];  %unit vector of Vf
%     %why only for XZ??

        for d = 2:r
            W(d-1, 1:3) = Cf(d, 1:3) - Cf(d-1, 1:3);
            WF(d-1,1) = sqrt(W(d-1,1).^2 + W(d-1,2).^2 + W(d-1,3).^2);
        end
        WOF = WF;

    for q = 1:r
        AoA(q,1) = 180.*acos(dot([chord(q,1) chord(q,3)],[Vf(q,1) Vf(q,3)])./(chord(q,4).*Vf(q,4)))./pi;    %AoA on XZ
        span(q,4) = sqrt(span(q,1).^2+span(q,2).^2+span(q,3).^2);
    end    % of the q

    for m =1:r
        Bp(m,1) = 180./pi.*acos(dot(Bl(m,5:7), [Bl(m,5) Bl(m,6) 0])./sqrt(Bl(m,5).^2+Bl(m,6).^2));  % body pitch
        %why no Z in pitchsdee4
    end % of the m loop
% Lift = 0.5.*1000.*2.*Farea(:,1).*CL.*Vf(:,4).^2;
% Drag = 0.5.*1000.*2.*Farea(:,1).*CD.*Vf(:,4).^2;
     BP(1,1) = nanmean(Bp);
% 
% for L=1:r
% %     VtMass(L,1) = VM(pi.*a(L,1:2)./180,0.048);   % returnes the the virtual mass
%     VtMass(L,1) = VMAM(pi.*a(L,1:2)./180,span(L,4));   % returnes the the virtual mass
% end
% AccelRec(:,1:3) = -2.*Af(:,1:3).*VtMass(:,1);
% %mestroke = takestnum(:,1).*250
% 
% % Lift = 0.5.*1000.*2.*0.001.*CL.*Vf(:,4).^2;
% % Drag = 0.5.*1000.*2.*0.001.*CD.*Vf(:,4).^2;
    Res1(i).dat = [BC(frms(i,1) : frms(i,2),:)];
    
  % Res(i).T = [stperiod];
%     Res1(i).force = [CL(frms(i,1):frms(i,2),1), ...
%                  CD(frms(i,1):frms(i,2),1), ...
%                  Lift(frms(i,1):frms(i,2),1), ...
%                  Drag(frms(i,1):frms(i,2),1),...
%                  -Drag(frms(i,1):frms(i,2),1).*Vf(frms(i,1):frms(i,2),5:7),...  % for figure 6
%                  Ldir(frms(i,1):frms(i,2), 1:3).* Lift(frms(i,1):frms(i,2), 1),...  %for figure 6
%                  AccelRec(frms(i,1):frms(i,2), 1:3)];
%                  
    Res1(i).V = [V(frms(i,1):frms(i,2), :),Vf(frms(i,1):frms(i,2),1:4)];   % 1-3 swimming speed 4-6 foot speed relative to water
    Res1(i).CF = [Cf(frms(i,1) : frms(i,2), 1:3),CfBC(frms(i,1) : frms(i,2), 1:3)];   % 1-3 Foot center of force relative to water ,4-6 relative to body
    Res1(i).A = [AA(frms(i,1):frms(i,2),:)];%,Farea(frms(i,1):frms(i,2),:)];
    Res1(i).Body_Length = [Bl(frms(i,1) : frms(i,2), :)];
    Res1(i).aoa = [a(frms(i,1):frms(i,2),1), AoA(frms(i,1):frms(i,2),1)];   % the 3D AoA (from duckattack) and from 2D in the XZ plane
    Res1(i).timenorm = timenorm;
    Res1(i).V7 = V7(frms(i,1):frms(i,2), :);
    Res1(i).V7mean  = nanmean(V7(frms(i,1):frms(i,2), 4));    % mean speed of pt 7, relative to water
    Res1(i).Wa = Wa(frms(i,1):frms(i,2),1:3);
    Res1(i).chord = chord(frms(i,1):frms(i,2),1:3);
    ResAmp1(i).deghor = deghor(1,1);
    ResAmp1(i).deglat = deglat(1,1);
    Vswim = mean(V(frms(i,1):frms(i,2), :));
    Vswim(1,4) = sqrt(Vswim(1,1).^2+Vswim(1,2).^2+Vswim(1,3).^2);
    % Fxdrag(i,1) = nanmean(Res1(i).force(:,5));
    % Fxlift(i,1) = nanmean(Res1(i).force(:,8));
    % Fxacc(i,1) = nanmean(Res1(i).force(:,11));
    % Fxtotal(i,1) = Fxdrag(i,1) + Fxlift(i,1) + Fxacc(i,1);
    % Fzdrag(i,1) = nanmean(Res1(i).force(:,7));
    % Fzlift(i,1) = nanmean(Res1(i).force(:,10));
    % Fzacc(i,1) = nanmean(Res1(i).force(:,13));
    % Fztotal(i,1) = Fzdrag(i,1) + Fzlift(i,1) + Fzacc(i,1);
    ResBp1(i).dat = BP(1,1);
    ResAmp1(i).dat = Amp(1,3);
    Res1(i).WOF = nansum(WOF(frms(i,1):frms(i,2),1));
    Res1(i).WBCF = nansum(WBCF(frms(i,1):frms(i,2),1));
    Res1(i).Str = Amp(1,3)*freq(i,1)./Vswim(1,4);
    ResAmp1(i).Vswim = Vswim(1,4);
    ResAmp1(i).freq = freq(i,1);
    ResAmp1(i).Time = tstroke;
    ResAmp1(i).ATime = fullcycle;
    % ResAmp1(i).Fxdrag = Fxdrag(i,1);
    % ResAmp1(i).Fxlift = Fxlift(i,1);
    % ResAmp1(i).Fxacc = Fxacc(i,1);
    % ResAmp1(i).Fxtotal = Fxtotal(i,1);
    % ResAmp1(i).Fzdrag = Fzdrag(i,1);
    % ResAmp1(i).Fzlift = Fzlift(i,1);
    % ResAmp1(i).Fzacc = Fzacc(i,1);
    % ResAmp1(i).Fztotal = Fztotal(i,1);
    % %ResAmp1(i).freq = freq;
    ResAmp1(i).bl = bl(1,1);
    clearvars -except Res1 FN frms i FR ResBp1 ResAmp1 freq flg stperiod takestnum time timenorm cord AoA Farea Time FS
end     % of the i
% spline to normalized time
folder = 'C:\Users\hagar\OneDrive\Desktop\for Phd!\question2\diving';
save(fullfile(folder, 'HemiduckMandarin_results.mat'), 'Res1');
end