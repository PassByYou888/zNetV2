object FormNatServer: TFormNatServer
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
      Caption = '内网穿透 · 公网侧'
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
      Caption = '这里只有两层端口：10100 收隧道，10101 收访客——10101 后面没有本地服务，全靠隧道送回内网'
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
      Caption = '1426'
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
    Height = 176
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
      Caption = '穿透端点'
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
      Height = 134
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapListen: TLabel
        Left = 0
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
      object FEdListen: TEdit
        Text = '10100'
        Left = 64
        Top = 6
        Width = 90
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapVisit: TLabel
        Left = 170
        Top = 10
        Width = 60
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '访客口'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdVisit: TEdit
        Text = '10101'
        Left = 234
        Top = 6
        Width = 90
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapName: TLabel
        Left = 340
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
        Left = 404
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
        Left = 516
        Top = 4
        Width = 140
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '启动穿透端点'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 666
        Top = 4
        Width = 90
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '停止'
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
        Width = 540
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
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '映射名必须与 1427 里填的完全一致：它既是两端的约定，也是这条隧道在内网那一侧的钥匙。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardBridgeBox: TPanel
    Left = 16
    Top = 276
    Width = 1088
    Height = 104
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardBridgeAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardBridgeTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '隧道状态'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardBridgeBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 62
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapTunnel: TLabel
        Left = 0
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
      object FValTunnel: TLabel
        Left = 0
        Top = 20
        Width = 300
        Height = 26
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未接通'
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapMapped: TLabel
        Left = 340
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '映射目标'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValMapped: TLabel
        Left = 340
        Top = 20
        Width = 380
        Height = 26
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '—'
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapVisitCnt: TLabel
        Left = 760
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '访客会话'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValVisitCnt: TLabel
        Left = 760
        Top = 20
        Width = 120
        Height = 26
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '0'
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardProbeBox: TPanel
    Left = 16
    Top = 392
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
    object FCardProbeAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardProbeTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '模拟外部访客'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardProbeBody: TPanel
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
      object FCapText: TLabel
        Left = 0
        Top = 10
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '发一句话'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdText: TEdit
        Left = 74
        Top = 6
        Width = 380
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '你好，内网'
      end
      object FBtnProbe: TButton
        Left = 470
        Top = 4
        Width = 160
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '从访客口连进去'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnProbeClick
        Enabled = False
      end
      object FCapReply: TLabel
        Left = 0
        Top = 56
        Width = 200
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '访客拿到的回包'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValReply: TLabel
        Left = 0
        Top = 76
        Width = 1052
        Height = 30
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '还没有访客'
        Font.Color = 2105376
        Font.Height = -23
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 554
    Width = 1088
    Height = 178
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
      Caption = '端点日志'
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
      Height = 136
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
        Height = 136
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
      Caption = '1426 · 公网侧 · XNAT 汇聚端点'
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

