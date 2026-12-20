object FormC4NatClient: TFormC4NatClient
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
      Caption = '内网命令网关 · 内网侧'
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
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '服务只监听 127.0.0.1:10210，外网进不来；靠 XNAT 客户端把这个端口挂成名字'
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
      Caption = '1429'
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FCardSvcBox: TPanel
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
    object FCardSvcAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardSvcTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '内网服务 + 挂映射'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardSvcBody: TPanel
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
      object FCapPeer: TLabel
        Left = 0
        Top = 10
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '公网端点'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPeer: TEdit
        Text = '10110'
        Left = 74
        Top = 6
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapPort: TLabel
        Left = 200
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
      object FEdPort: TEdit
        Text = '10210'
        Left = 274
        Top = 6
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapName: TLabel
        Left = 400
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
        Left = 464
        Top = 6
        Width = 140
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = 'gw'
      end
      object FBtnStart: TButton
        Left = 0
        Top = 50
        Width = 190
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
        Left = 200
        Top = 50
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
        Left = 310
        Top = 62
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 330
        Top = 58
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
        Left = 0
        Top = 96
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '顺序：先开 1428 的穿透端点，再点这里。映射名两侧必须一字不差。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardMapBox: TPanel
    Left = 16
    Top = 276
    Width = 1088
    Height = 158
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardMapAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardMapTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '挂出去的样子'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardMapBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 116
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
        Width = 60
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
        Height = 30
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '未接通'
        Font.Color = 2105376
        Font.Height = -23
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapTarget: TLabel
        Left = 330
        Top = 0
        Width = 100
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
      object FValTarget: TLabel
        Left = 330
        Top = 20
        Width = 712
        Height = 30
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '—'
        Font.Color = 2105376
        Font.Height = -23
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapSess: TLabel
        Left = 0
        Top = 62
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '外网来访 IP'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValSess: TLabel
        Left = 130
        Top = 60
        Width = 922
        Height = 22
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '—'
        Font.Color = 5921370
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardCallsBox: TPanel
    Left = 16
    Top = 446
    Width = 1088
    Height = 132
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardCallsAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardCallsTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '内网服务收到的调用'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardCallsBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 90
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapEcho: TLabel
        Left = 0
        Top = 0
        Width = 200
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'gw/echo 回声'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValEcho: TLabel
        Left = 0
        Top = 20
        Width = 180
        Height = 32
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
      object FCapStat: TLabel
        Left = 230
        Top = 0
        Width = 220
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'gw/stat 内网状态'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValStat: TLabel
        Left = 230
        Top = 20
        Width = 180
        Height = 32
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
      object FCapTime: TLabel
        Left = 460
        Top = 0
        Width = 220
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = 'gw/time 内网时间'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValTime: TLabel
        Left = 460
        Top = 20
        Width = 180
        Height = 32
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
      object FCapNote: TLabel
        Left = 0
        Top = 62
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '这三个计数只会在公网侧真穿过隧道调用时增长——内网自己没发起过任何请求。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 590
    Width = 1088
    Height = 142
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
      Height = 100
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
        Height = 100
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
      Width = 560
      Height = 18
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '1429 · 内网侧 · 服务挂到隧道后面'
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

