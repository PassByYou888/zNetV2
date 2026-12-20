program _1494_LinkTest;

{ 1494 - the smallest possible Delphi console program.

  Its only job is to prove that a Delphi binary can be produced and started at
  all, as the counterpart of the Linux64 staging tree in ..\_1494_delphi_linux
  (its README explains the cross compile). It prints one line and exits; no
  window, so no form.

  Renamed from linktest.dpr so the file carries the same _1494_ prefix as the
  rest of the family, and given a .dproj because every Delphi project here must
  have one. }

{$APPTYPE CONSOLE}

begin
  Writeln('hello from linux64');
end.
