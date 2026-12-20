object FormNatClient: TFormNatClient
  ClientHeight = 780
  ClientWidth = 1120
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnResize = FormResize
  PixelsPerInch = 96
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 76
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 480
      Height = 34
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '内网穿透 · 内网侧'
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
      Width = 900
      Height = 20
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '本机服务只开在 127.0.0.1，外网访问不到；把它按名字挂到公网端点，就有人能穿过来了'
      Font.Color = 5921370
      Font.Height = -16
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FBadge: TLabel
      Left = 1036
      Top = 26
      Width = 60
      Height = 22
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '1427'
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FCardCfgBox: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 200
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardCfgAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardCfgTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '本机服务与穿透配置'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardCfgBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 158
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapInner: TLabel
        Left = 0
        Top = 10
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '内网端口'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdInner: TEdit
        Text = '10200'
        Left = 74
        Top = 6
        Width = 80
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapHost: TLabel
        Left = 170
        Top = 10
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '穿透端点'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdHost: TEdit
        Left = 244
        Top = 6
        Width = 130
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '127.0.0.1'
      end
      object FCapPort: TLabel
        Left = 384
        Top = 10
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '隧道口'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPort: TEdit
        Text = '10100'
        Left = 448
        Top = 6
        Width = 80
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapName: TLabel
        Left = 544
        Top = 10
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '映射名'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdName: TEdit
        Left = 608
        Top = 6
        Width = 90
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = 'demo'
      end
      object FBtnStart: TButton
        Left = 714
        Top = 4
        Width = 170
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '起服务并挂上隧道'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 894
        Top = 4
        Width = 90
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '断开'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnStopClick
        Enabled = False
      end
      object FDot: TShape
        Left = 2
        Top = 60
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 22
        Top = 56
        Width = 640
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未启动'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FHint: TLabel
        Left = 22
        Top = 82
        Width = 940
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '映射名要和 1426 上填的一致；名字对上以后，隧道会把公网访客直接转成本机这条连接。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardStatBox: TPanel
    Left = 16
    Top = 300
    Width = 1088
    Height = 150
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardStatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardStatTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '两侧状态'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardStatBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 108
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapInnerState: TLabel
        Left = 0
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '本机服务'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValInnerState: TLabel
        Left = 0
        Top = 20
        Width = 320
        Height = 26
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未启动'
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapTunnelState: TLabel
        Left = 360
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '隧道'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValTunnelState: TLabel
        Left = 360
        Top = 20
        Width = 380
        Height = 26
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未连接'
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapHits: TLabel
        Left = 0
        Top = 62
        Width = 160
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '被穿透访问次数'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValHits: TLabel
        Left = 0
        Top = 72
        Width = 120
        Height = 30
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '0'
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapWho: TLabel
        Left = 160
        Top = 62
        Width = 220
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '最近一次访客看到的来源'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValWho: TLabel
        Left = 160
        Top = 84
        Width = 700
        Height = 24
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '—'
        Font.Color = 5921370
        Font.Height = -19
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 462
    Width = 1088
    Height = 270
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardLogAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 0
      Pen.Color = 0
      Shape = stRectangle
    end
    object FCardLogTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '内网日志'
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
      Width = 1052
      Height = 228
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FMemo: TMemo
        Left = 0
        Top = 0
        Width = 1052
        Height = 228
        Font.Charset = DEFAULT_CHARSET
        BorderStyle = bsNone
        Color = 16579836
        Font.Color = 2105376
        Font.Height = -15
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
        WordWrap = True
      end
    end
  end
  object FStatus: TPanel
    Left = 0
    Top = 748
    Width = 1120
    Height = 32
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    object FStatusLeft: TLabel
      Left = 16
      Top = 8
      Width = 520
      Height = 18
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '1427 · 内网侧 · 映射本机服务'
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 904
      Top = 8
      Width = 200
      Height = 18
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = ''''''
      Font.Color = 9211020
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
end

