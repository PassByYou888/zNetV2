object FormDualMain: TFormDualMain
  Left = 0
  Top = 0
  Caption = 'ZNet 双主线程 · 第二个主线程里跑一整套 ZNet（1492）'
  ClientHeight = 940
  ClientWidth = 1120
  Color = 15922165
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  Constraints.MinWidth = 1020
  Constraints.MinHeight = 900
  PixelsPerInch = 96
  TextHeight = 20
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    Align = alTop
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 130
      Height = 34
      Caption = '双主线程'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -29
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FSubTitle: TLabel
      Left = 26
      Top = 48
      Width = 880
      Height = 20
      Caption = '同一个进程里两个主线程：ZNet 整套服务端与客户端都跑在第二个主线程内，UI 线程只读计数器'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FBadge: TLabel
      Left = 1044
      Top = 26
      Width = 40
      Height = 22
      Anchors = [akTop, akRight]
      Caption = '1492'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FStatus: TPanel
    Left = 0
    Top = 908
    Width = 1120
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 1
    object FStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 260
      Height = 18
      Caption = '1492 · 双主线程 · ZNet in thread 2'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 1004
      Top = 8
      Width = 100
      Height = 18
      Anchors = [akTop, akRight]
      Alignment = taRightJustify
      AutoSize = False
      Caption = '00:00:00'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FCardThreads: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 208
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 2
    object FCardThreadsAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardThreadsTitle: TLabel
      Left = 20
      Top = 12
      Width = 230
      Height = 17
      Caption = '两个主线程 · 各自的同步队列'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardThreadsBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 166
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FDot1: TShape
        Left = 2
        Top = 8
        Width = 12
        Height = 12
        Brush.Color = 4168260
        Pen.Color = 4168260
        Shape = stCircle
      end
      object FLbT1: TLabel
        Left = 22
        Top = 4
        Width = 280
        Height = 20
        Caption = '线程 1 · RTL 引导线程 / UI'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FDot2: TShape
        Left = 2
        Top = 36
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FLbT2: TLabel
        Left = 22
        Top = 32
        Width = 300
        Height = 20
        Caption = '线程 2 · Z 模拟主线程：未启动'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FLbIds: TLabel
        Left = 22
        Top = 62
        Width = 760
        Height = 20
        AutoSize = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FBtnStart: TButton
        Left = 862
        Top = 4
        Width = 190
        Height = 36
        Anchors = [akTop, akRight]
        Caption = '启动第二个主线程'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 0
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 862
        Top = 46
        Width = 190
        Height = 36
        Anchors = [akTop, akRight]
        Caption = '结束第二个主线程'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        OnClick = BtnStopClick
      end
      object FHint1: TLabel
        Left = 22
        Top = 96
        Width = 1012
        Height = 60
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '它不是普通工作线程：有自己的软同步队列；运行期间 Z 的 Main_Thread_ID 指向它，RTL 的 MainThreadID 则一点没变。'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        WordWrap = True
      end
    end
  end
  object FCardNet: TPanel
    Left = 16
    Top = 308
    Width = 1088
    Height = 204
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 3
    object FCardNetAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardNetTitle: TLabel
      Left = 20
      Top = 12
      Width = 220
      Height = 17
      Caption = 'ZNet 跑在第二个主线程里'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardNetBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 162
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapListen: TLabel
        Left = 0
        Top = 0
        Width = 90
        Height = 18
        Caption = '监听 127.0.0.1'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValListen: TLabel
        Left = 0
        Top = 20
        Width = 150
        Height = 30
        Caption = '-'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapLink: TLabel
        Left = 155
        Top = 0
        Width = 70
        Height = 18
        Caption = '客户端连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValLink: TLabel
        Left = 155
        Top = 20
        Width = 150
        Height = 30
        Caption = '-'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapDone: TLabel
        Left = 310
        Top = 0
        Width = 56
        Height = 18
        Caption = '往返完成'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValDone: TLabel
        Left = 310
        Top = 20
        Width = 150
        Height = 30
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapFlight: TLabel
        Left = 465
        Top = 0
        Width = 28
        Height = 18
        Caption = '在途'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValFlight: TLabel
        Left = 465
        Top = 20
        Width = 150
        Height = 30
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapAvg: TLabel
        Left = 620
        Top = 0
        Width = 56
        Height = 18
        Caption = '平均往返'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValAvg: TLabel
        Left = 620
        Top = 20
        Width = 150
        Height = 30
        Caption = '-'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapMax: TLabel
        Left = 775
        Top = 0
        Width = 56
        Height = 18
        Caption = '最慢一条'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValMax: TLabel
        Left = 775
        Top = 20
        Width = 150
        Height = 30
        Caption = '-'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FBtnPing: TButton
        Left = 0
        Top = 66
        Width = 180
        Height = 36
        Caption = '跑 2000 次往返'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        OnClick = BtnPingClick
      end
      object FBtnStress: TButton
        Left = 190
        Top = 66
        Width = 170
        Height = 36
        Caption = '压测 20000 次'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        OnClick = BtnStressClick
      end
      object FHint2: TLabel
        Left = 0
        Top = 112
        Width = 1012
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '命令在第二个主线程发出、回执也在那线程回来；8 条同时在途，单次往返 1~2ms，2 万次 3~4 秒。'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardBeat: TPanel
    Left = 16
    Top = 524
    Width = 1088
    Height = 156
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alTop
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 4
    object FCardBeatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardBeatTitle: TLabel
      Left = 20
      Top = 12
      Width = 180
      Height = 17
      Caption = 'UI 线程有没有被拖住'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardBeatBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 114
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapBeat: TLabel
        Left = 0
        Top = 0
        Width = 56
        Height = 18
        Caption = '心跳次数'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValBeat: TLabel
        Left = 0
        Top = 20
        Width = 150
        Height = 30
        Caption = '0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapBeatAvg: TLabel
        Left = 155
        Top = 0
        Width = 56
        Height = 18
        Caption = '平均间隔'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValBeatAvg: TLabel
        Left = 155
        Top = 20
        Width = 150
        Height = 30
        Caption = '- ms'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapBeatMax: TLabel
        Left = 310
        Top = 0
        Width = 56
        Height = 18
        Caption = '最大间隔'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValBeatMax: TLabel
        Left = 310
        Top = 20
        Width = 150
        Height = 30
        Caption = '- ms'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FBtnBeatReset: TButton
        Left = 0
        Top = 62
        Width = 150
        Height = 36
        Caption = '重置心跳'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        OnClick = BtnBeatResetClick
      end
      object FHint3: TLabel
        Left = 170
        Top = 74
        Width = 830
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '这个定时器就是 UI 线程本身。压测时最大间隔如果只有几十毫秒，说明那两万次往返确实没占住消息循环。'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLog: TPanel
    Left = 16
    Top = 692
    Width = 1088
    Height = 204
    Margins.Left = 16
    Margins.Top = 12
    Margins.Right = 16
    Margins.Bottom = 0
    Align = alClient
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 5
    object FCardLogAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardLogTitle: TLabel
      Left = 20
      Top = 12
      Width = 200
      Height = 17
      Caption = '两个主线程各自的日志'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardLogBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 162
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FMemo: TMemo
        Left = 0
        Top = 0
        Width = 1052
        Height = 162
        Align = alClient
        BorderStyle = bsNone
        Color = 16579836
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -15
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
      end
    end
  end
end
