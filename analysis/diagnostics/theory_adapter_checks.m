function theory_adapter_checks
here=fileparts(mfilename('fullpath'));analysisRoot=fileparts(here);project=fileparts(analysisRoot);
addpath(fullfile(analysisRoot,'02_code'));addpath(fullfile(analysisRoot,'02_code','vendor'));
rng(20261017,'twister');scales=10.^(-16:4:16);q=(0:256)'*pi/257;rows=struct([]);checks=0;maxcov=0;maxrestore=0;
for ci=1:24
 X=cumsum(randn(21,2));if mod(ci,6)==0,X(:,2)=2*X(:,1)+3;end
 if ci==24,X=ones(21,2);end
 for K=[4 8 16]
  a=(0:K-1)'*pi/K;[~,ra]=dtstudy.truth(X*[cos(a),sin(a)]',[3 5]);[~,rq]=dtstudy.truth(X*[cos(q),sin(q)]',[3 5]);
  for mi=1:2
   r=ra(:,mi);truth=rq(:,mi);opts=struct('referenceRoots',truth);base=dtstudy.directional_envelope(a,r,q,opts);
   tol=1e-10*max([r;realmin]);assert(all(truth>=base.lower-tol&truth<=base.upper+tol));checks=checks+numel(q);
   for s=scales
    opt=struct('referenceRoots',s*truth);e=dtstudy.directional_envelope(a,s*r,q,opt);
    residual=max(abs([e.lower/s-base.lower;e.upper/s-base.upper]));rel=residual/max([base.upper;realmin]);maxcov=max(maxcov,rel);
    assert(rel<1e-11);assert(all(s*truth>=e.lower-s*tol&s*truth<=e.upper+s*tol));
    assert(e.machineCertified==false);assert(e.strictViolations==0);assert(e.guardedViolations==0);
    maxrestore=max(maxrestore,max(abs(e.anchorRoots-s*r)));if all(r==0),assert(all([e.lower;e.upper;e.vertices(:);e.outwardGuard;e.validationTolerance]==0));end
   end
  end
 end
end
a=(0:7)'*pi/8;r=sqrt(cos(a).^2+4*sin(a).^2);opts=struct('anchorLower',.99*r,'anchorUpper',1.01*r,'referenceRoots',sqrt(cos(q).^2+4*sin(q).^2),'anchorDirections',[cos(a),sin(a)],'queryDirections',[cos(q),sin(q)]);
b=dtstudy.directional_envelope(a,r,q,opts);fields={'lowerRaw','upperRaw','lower','upper','vertices','anchorLower','anchorUpper','outwardGuard','maxUpperStripViolation','maxLowerContactViolation','maxCapContactResidual','validationTolerance'};
for s=scales
 o=opts;o.anchorLower=s*o.anchorLower;o.anchorUpper=s*o.anchorUpper;o.referenceRoots=s*o.referenceRoots;e=dtstudy.directional_envelope(a,s*r,q,o);
 for k=1:numel(fields),d=abs(e.(fields{k})/s-b.(fields{k}));assert(max(d(:))<1e-11);end
 for k=1:numel(b.caps),assert(max(abs(e.caps{k}/s-b.caps{k}),[],'all')<1e-11);end
end
bad={@()dtstudy.directional_envelope([0;0],[0;0],q),@()dtstudy.directional_envelope([0;pi/2],[-1;0],q),@()dtstudy.directional_envelope([0;pi/2],[0;0],q,struct('anchorDirections',ones(2))),@()dtstudy.directional_envelope([0;pi/2],[0;0],q,struct('anchorLower',[1;0],'anchorUpper',[0;0]))};
for k=1:numel(bad),rejected=false;try,bad{k}();catch,rejected=true;end;assert(rejected);end
out=struct('Status','PASS','Runtime',version,'Platform',computer,'BaseDirectionalChecks',checks,'ScaleCount',numel(scales),'ScaledDirectionalChecks',checks*numel(scales),'Scales',scales,'MaxRelativeScaleCovarianceError',maxcov,'MaxAnchorRestorationError',maxrestore,'InvalidInputCasesRejected',numel(bad),'ZeroSupportValidated',true,'IntervalFieldsValidated',true,'NotMachineProof',true);
f=fopen(fullfile(here,'theory_adapter_checks.json'),'w');fprintf(f,'%s',jsonencode(out,PrettyPrint=true));fclose(f);disp(out);
end
