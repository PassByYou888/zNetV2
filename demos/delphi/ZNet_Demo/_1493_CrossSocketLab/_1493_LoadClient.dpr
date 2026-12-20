program _1493_LoadClient;
{ Raw-Winsock load generator for the CrossSocket load lab.

  Why not drive this with TPhysicsClient: the client side of this test is not
  the subject. A hundred thousand client objects would put the client's own
  framework in the measurement path and would also cap the test at whatever the
  client can do. Plain sockets bound to distinct 127.0.0.x addresses keep the
  only variable the server, and 127/8 gives more source ports than one address
  could ever provide (a single IP runs out at ~64k, which is below the target).

  Sequence: bind+connect count sockets one by one, hold them open, optionally
  echo on a sample to prove the accept path still carries data, then close. }

{$APPTYPE CONSOLE}

uses
  SysUtils, Windows, WinSock;

const
  // First source port used per address. 26000..65535 leaves ~3950 ports per
  // 127.0.0.x address: 16 addresses x 3950 = 63k, so 100k needs 32 addresses;
  // the range starts at 26000 to stay clear of the listener on 21980.
  CPortBase = 26000;

var
  GT0: Cardinal;

function Elapsed: Cardinal;
begin
  Result := GetTickCount - GT0;
end;

function ParseInt(const s: string; d: Integer): Integer;
begin
  Result := StrToIntDef(s, d);
end;

var
  Host: string;
  Port, Count, IpSpan, HoldSec, EchoCount, IpBase: Integer;
  Wsa: TWSAData;
  Socks: array of TSocket;
  Addr, Local: TSockAddrIn;
  I, Ok, Fail, N: Integer;
  ErrCodes: array [0 .. 4] of Integer;
  ErrCount: Integer;
  LastErr: Integer;
  TLast: Cardinal;
  Buf: array [0 .. 255] of AnsiChar;
  Sent, Got: Integer;
  Req: string;
  Timeout: Integer;
  S: TSocket;
  SmallBuf: Integer;

  procedure NoteErr(code: Integer);
  var
    k: Integer;
  begin
    for k := 0 to ErrCount - 1 do
      if ErrCodes[k] = code then
        Exit;
    if ErrCount < Length(ErrCodes) then
      begin
        ErrCodes[ErrCount] := code;
        Inc(ErrCount);
      end;
  end;

begin
  GT0 := GetTickCount;
  Host := ParamStr(1);
  if Host = '' then
    Host := '127.0.0.1';
  Port := ParseInt(ParamStr(2), 21980);
  Count := ParseInt(ParamStr(3), 1000);
  IpSpan := ParseInt(ParamStr(4), 8);
  HoldSec := ParseInt(ParamStr(5), 30);
  EchoCount := ParseInt(ParamStr(6), 0);
  // IpBase lets two client processes cover disjoint slices of 127.0.0.0/8, so
  // the 100k target can be split without overlapping source addresses.
  IpBase := ParseInt(ParamStr(7), 1);
  if IpSpan < 1 then
    IpSpan := 1;
  if IpSpan > 200 then
    IpSpan := 200;

  if WSAStartup($0202, Wsa) <> 0 then
    begin
      WriteLn('wsa_startup_failed');
      Halt(2);
    end;

  SetLength(Socks, Count);
  FillChar(Addr, SizeOf(Addr), 0);
  Addr.sin_family := AF_INET;
  Addr.sin_port := htons(Port);
  Addr.sin_addr.S_addr := inet_addr(PAnsiChar(AnsiString(Host)));

  Ok := 0;
  Fail := 0;
  ErrCount := 0;
  LastErr := 0;
  TLast := GetTickCount;
  WriteLn(Format('target=%s:%d count=%d ip_span=%d hold=%d', [Host, Port, Count, IpSpan, HoldSec]));

  for I := 0 to Count - 1 do
    begin
      S := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
      if S = INVALID_SOCKET then
        begin
          Inc(Fail);
          NoteErr(WSAGetLastError);
          Continue;
        end;

      // Keep the kernel's per-socket buffers tiny. With Windows' default 64KB
      // send/rcv buffers, 100k sockets on one box cost gigabytes of non-paged
      // pool and connect() starts returning WSAENOBUFS (10055) around 35k - the
      // first 100k attempt died exactly there. This client never sends payload,
      // so a few hundred bytes of buffer is all it can ever use.
      SmallBuf := 512;
      setsockopt(S, SOL_SOCKET, SO_RCVBUF, @SmallBuf, SizeOf(SmallBuf));
      setsockopt(S, SOL_SOCKET, SO_SNDBUF, @SmallBuf, SizeOf(SmallBuf));

      // Source address cycles over 127.0.0.1 .. 127.0.0.(IpSpan). Every address
      // brings its own ephemeral port range, which is the only way to get past
      // the 64k ceiling on a single loopback address.
      FillChar(Local, SizeOf(Local), 0);
      Local.sin_family := AF_INET;
      // Explicit source port, one slice per address: Windows allocates port 0
      // from the machine-wide dynamic range (here 30000..65535, i.e. 35535
      // ports) and ignores the fact that the addresses differ, so the ramp died
      // at 35493 with WSAENOBUFS. Binding a chosen port skips that pool.
      Local.sin_port := htons(CPortBase + (I div IpSpan));
      Local.sin_addr.S_addr := inet_addr(PAnsiChar(AnsiString('127.0.0.' + IntToStr(IpBase + (I mod IpSpan)))));
      if bind(S, TSockAddr(Local), SizeOf(Local)) <> 0 then
        begin
          Inc(Fail);
          NoteErr(WSAGetLastError);
          closesocket(S);
          Continue;
        end;

      if connect(S, TSockAddr(Addr), SizeOf(Addr)) <> 0 then
        begin
          Inc(Fail);
          NoteErr(WSAGetLastError);
          closesocket(S);
          Continue;
        end;

      Socks[Ok] := S;
      Inc(Ok);

      if (I mod 5000) = 4999 then
        begin
          WriteLn(Format('t=%d tried=%d ok=%d fail=%d rate=%d/s',
            [Elapsed, I + 1, Ok, Fail, Ok * 1000 div (Int64(Elapsed) + 1)]));
          Flush(Output);
        end;
    end;

  WriteLn(Format('connected ok=%d fail=%d in %dms', [Ok, Fail, Elapsed]));
  if ErrCount > 0 then
    begin
      Write('error_codes=');
      for I := 0 to ErrCount - 1 do
        Write(Format('%d ', [ErrCodes[I]]));
      WriteLn('');
    end;
  Flush(Output);

  if EchoCount > Ok then
    EchoCount := Ok;
  if EchoCount > 0 then
    begin
      Sent := 0;
      Got := 0;
      for I := 0 to EchoCount - 1 do
        begin
          // Spread the sample across the whole set instead of hammering the
          // first N sockets: the accept path and the peer table are both
          // involved, and taking the head only would test one corner.
          S := Socks[(Int64(I) * Ok) div EchoCount];
          Timeout := 2000;
          setsockopt(S, SOL_SOCKET, SO_RCVTIMEO, @Timeout, SizeOf(Timeout));
          Req := 'ping ' + IntToStr(I) + #13#10;
          if send(S, PAnsiChar(AnsiString(Req))^, Length(Req), 0) = Length(Req) then
            Inc(Sent);
          N := recv(S, Buf, SizeOf(Buf) - 1, 0);
          if N > 0 then
            begin
              Buf[N] := #0;
              // Length-checked CompareMem instead of the deprecated StrLComp
              // alias: the reply must carry the full 10-byte token, and the
              // comparison never reads past what recv actually delivered
              // (the old StrLComp would keep going into the tail of Buf).
              if (N >= 10) and CompareMem(@Buf[0], PAnsiChar(AnsiString('pong ping ')), 10) then
                Inc(Got);
            end;
        end;
      WriteLn(Format('echo sent=%d got=%d of %d', [Sent, Got, EchoCount]));
      Flush(Output);
    end;

  WriteLn(Format('holding %ds with %d sockets open', [HoldSec, Ok]));
  Flush(Output);
  Sleep(HoldSec * 1000);

  for I := 0 to Ok - 1 do
    closesocket(Socks[I]);
  SetLength(Socks, 0);
  WriteLn(Format('closed all client_sockets total=%dms', [Elapsed]));
  Flush(Output);
  WSACleanup;
end.
