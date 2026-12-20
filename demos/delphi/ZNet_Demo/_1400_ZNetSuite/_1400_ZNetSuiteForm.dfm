object FormSuite: TFormSuite
  Left = 0
  Top = 0
  Caption = 'ZNet 套件（1400）'
  ClientHeight = 760
  ClientWidth = 1160
  Color = 15922165
  Constraints.MinHeight = 640
  Constraints.MinWidth = 980
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnCloseQuery = FormCloseQuery
  TextHeight = 21
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1160
    Height = 72
    Align = alTop
    BevelOuter = bvNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FTitle: TLabel
      Left = 22
      Top = 12
      Width = 150
      Height = 34
      Caption = 'ZNet 套件'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -27
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FSubTitle: TLabel
      Left = 24
      Top = 48
      Width = 640
      Height = 19
      Caption = '一个窗口走完五层：监听 → 连接 → 命令 → 批量 → 日志'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FBadge: TLabel
      Left = 1052
      Top = 20
      Width = 84
      Height = 28
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      Caption = '1400'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 12607488
      Font.Height = -20
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FNav: TListBox
    Left = 0
    Top = 72
    Width = 220
    Height = 658
    Align = alLeft
    BorderStyle = bsNone
    Color = 16777215
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 2105376
    Font.Height = -17
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ItemHeight = 44
    Style = lbOwnerDrawFixed
    Items.Strings = (
      '  概览'
      '  回环链路'
      '  批量吞吐'
      '  命令台'
      '  关于')
    ParentFont = False
    TabOrder = 1
    OnClick = NavClick
    OnDrawItem = NavDrawItem
  end
  object FStatus: TPanel
    Left = 0
    Top = 730
    Width = 1160
    Height = 30
    Align = alBottom
    BevelOuter = bvNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 2
    object FStatusLeft: TLabel
      Left = 20
      Top = 6
      Width = 420
      Height = 19
      Caption = '未做任何操作'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 1040
      Top = 6
      Width = 100
      Height = 19
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      Caption = '--:--:--'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -14
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FPages: TPageControl
    Left = 220
    Top = 72
    Width = 940
    Height = 658
    Align = alClient
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 2105376
    Font.Height = -14
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    TabOrder = 3
    object FTabOverview: TTabSheet
      TabVisible = False
      Caption = '概览'
      object FCardLayers: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 12
        Width = 312
        Height = 630
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 0
        Margins.Bottom = 12
        Align = alLeft
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FLayersAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 12607488
          Pen.Color = 12607488
          Shape = stRectangle
        end
        object FLayersTitle: TLabel
          Left = 20
          Top = 10
          Width = 120
          Height = 24
          Caption = '五层与基础库'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FLayers: TListBox
          AlignWithMargins = True
          Left = 16
          Top = 48
          Width = 280
          Height = 566
          Margins.Left = 16
          Margins.Top = 48
          Margins.Right = 16
          Margins.Bottom = 16
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ItemHeight = 38
          Style = lbOwnerDrawFixed
          ParentFont = False
          TabOrder = 0
          OnClick = LayerClick
          OnDrawItem = LayerDrawItem
        end
      end
      object FCardLayerDesc: TPanel
        AlignWithMargins = True
        Left = 336
        Top = 12
        Width = 592
        Height = 630
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 1
        object FLayerTitle: TLabel
          Left = 20
          Top = 10
          Width = 300
          Height = 24
          Caption = '这一层负责什么'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCardLayerDescAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 10395294
          Pen.Color = 10395294
          Shape = stRectangle
        end
        object FLayerMemo: TMemo
          AlignWithMargins = True
          Left = 20
          Top = 48
          Width = 556
          Height = 566
          Margins.Left = 20
          Margins.Top = 48
          Margins.Right = 16
          Margins.Bottom = 16
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 4210752
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          Lines.Strings = (
            '左边选一层，这里会说明它管什么、被谁用。')
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
    object FTabLoop: TTabSheet
      TabVisible = False
      Caption = '回环链路'
      object FCardEnd: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 12
        Width = 916
        Height = 132
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 0
        Align = alTop
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FEndAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 12607488
          Pen.Color = 12607488
          Shape = stRectangle
        end
        object FEndTitle: TLabel
          Left = 20
          Top = 10
          Width = 120
          Height = 24
          Caption = '端点'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapPort: TLabel
          Left = 20
          Top = 50
          Width = 68
          Height = 19
          Caption = '监听端口'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdPort: TEdit
          Left = 96
          Top = 46
          Width = 88
          Height = 28
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '14080'
        end
        object FBtnStart: TButton
          Left = 200
          Top = 42
          Width = 104
          Height = 32
          Caption = '启动监听'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          TabOrder = 1
          OnClick = BtnStartClick
        end
        object FBtnStop: TButton
          Left = 312
          Top = 42
          Width = 96
          Height = 32
          Caption = '停止监听'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 2
          OnClick = BtnStopClick
        end
        object FBtnConnect: TButton
          Left = 420
          Top = 42
          Width = 110
          Height = 32
          Caption = '连接本机'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 3
          OnClick = BtnConnectClick
        end
        object FBtnDisc: TButton
          Left = 542
          Top = 42
          Width = 84
          Height = 32
          Caption = '断开'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 4
          OnClick = BtnDisconnectClick
        end
        object FDot: TShape
          Left = 642
          Top = 52
          Width = 12
          Height = 12
          Brush.Color = 11843774
          Pen.Color = 11843774
          Shape = stCircle
        end
        object FState: TLabel
          Left = 664
          Top = 47
          Width = 240
          Height = 22
          Anchors = [akLeft, akTop, akRight]
          Caption = '未启动监听'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FHint: TLabel
          Left = 20
          Top = 92
          Width = 872
          Height = 19
          Anchors = [akLeft, akTop, akRight]
          Caption = '顺序：启动监听 → 连接本机 → 回到「往返一次」按一下；服务端和客户端都在这个进程里。'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
      end
      object FCardPing: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 156
        Width = 916
        Height = 148
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 0
        Align = alTop
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 1
        object FPingAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 14208000
          Pen.Color = 14208000
          Shape = stRectangle
        end
        object FPingTitle: TLabel
          Left = 20
          Top = 10
          Width = 120
          Height = 24
          Caption = '往返一次'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FBtnPing: TButton
          Left = 20
          Top = 44
          Width = 120
          Height = 36
          Caption = '发一条'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          TabOrder = 0
          OnClick = BtnPingClick
        end
        object FCapSent: TLabel
          Left = 166
          Top = 44
          Width = 100
          Height = 18
          Caption = '已发'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValSent: TLabel
          Left = 166
          Top = 64
          Width = 100
          Height = 34
          Caption = '0'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapLast: TLabel
          Left = 300
          Top = 44
          Width = 100
          Height = 18
          Caption = '最后一次往返'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValLast: TLabel
          Left = 300
          Top = 64
          Width = 160
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapAvg: TLabel
          Left = 494
          Top = 44
          Width = 100
          Height = 18
          Caption = '平均往返'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValAvg: TLabel
          Left = 494
          Top = 64
          Width = 160
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapEcho: TLabel
          Left = 676
          Top = 44
          Width = 200
          Height = 18
          Anchors = [akLeft, akTop, akRight]
          Caption = '服务端回话'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValEcho: TLabel
          Left = 676
          Top = 66
          Width = 216
          Height = 22
          Anchors = [akLeft, akTop, akRight]
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
      end
      object FCardLog: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 316
        Width = 916
        Height = 328
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 2
        object FLogAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 10395294
          Pen.Color = 10395294
          Shape = stRectangle
        end
        object FLogTitle: TLabel
          Left = 20
          Top = 10
          Width = 120
          Height = 24
          Caption = '日志'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FMemo: TMemo
          AlignWithMargins = True
          Left = 20
          Top = 44
          Width = 880
          Height = 270
          Margins.Left = 20
          Margins.Top = 44
          Margins.Right = 16
          Margins.Bottom = 14
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 4210752
          Font.Height = -14
          Font.Name = 'Consolas'
          Font.Style = []
          Lines.Strings = (
            '')
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
    object FTabBulk: TTabSheet
      TabVisible = False
      Caption = '批量吞吐'
      object FCardBulkCfg: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 12
        Width = 916
        Height = 140
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 0
        Align = alTop
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FBulkCfgAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 12607488
          Pen.Color = 12607488
          Shape = stRectangle
        end
        object FBulkCfgTitle: TLabel
          Left = 20
          Top = 10
          Width = 160
          Height = 24
          Caption = '跑一批'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapCount: TLabel
          Left = 20
          Top = 50
          Width = 34
          Height = 19
          Caption = '次数'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdCount: TEdit
          Left = 62
          Top = 46
          Width = 86
          Height = 28
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '200'
        end
        object FCapSize: TLabel
          Left = 170
          Top = 50
          Width = 62
          Height = 19
          Caption = '每次字节'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdSize: TEdit
          Left = 240
          Top = 46
          Width = 92
          Height = 28
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '1024'
        end
        object FBtnBulkStart: TButton
          Left = 356
          Top = 42
          Width = 104
          Height = 32
          Caption = '开始'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          TabOrder = 2
          OnClick = BtnBulkStartClick
        end
        object FBtnBulkStop: TButton
          Left = 468
          Top = 42
          Width = 96
          Height = 32
          Caption = '停止批量'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 3
          OnClick = BtnBulkStopClick
        end
        object FProg: TProgressBar
          Left = 20
          Top = 94
          Width = 876
          Height = 18
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 4
        end
      end
      object FCardBulkStat: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 164
        Width = 916
        Height = 158
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 0
        Align = alTop
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 1
        object FBulkStatAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 14208000
          Pen.Color = 14208000
          Shape = stRectangle
        end
        object FBulkStatTitle: TLabel
          Left = 20
          Top = 10
          Width = 160
          Height = 24
          Caption = '这一批的结果'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapTotal: TLabel
          Left = 20
          Top = 44
          Width = 80
          Height = 18
          Caption = '总耗时'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValTotal: TLabel
          Left = 20
          Top = 64
          Width = 120
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapAvgB: TLabel
          Left = 160
          Top = 44
          Width = 80
          Height = 18
          Caption = '平均每次'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValAvgB: TLabel
          Left = 160
          Top = 64
          Width = 120
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapMin: TLabel
          Left = 300
          Top = 44
          Width = 80
          Height = 18
          Caption = '最快'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValMin: TLabel
          Left = 300
          Top = 64
          Width = 120
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapMax: TLabel
          Left = 440
          Top = 44
          Width = 80
          Height = 18
          Caption = '最慢'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValMax: TLabel
          Left = 440
          Top = 64
          Width = 120
          Height = 34
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapRate: TLabel
          Left = 580
          Top = 44
          Width = 200
          Height = 18
          Anchors = [akLeft, akTop, akRight]
          Caption = '吞吐（按载荷算）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FValRate: TLabel
          Left = 580
          Top = 64
          Width = 312
          Height = 34
          Anchors = [akLeft, akTop, akRight]
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FBulkHint: TLabel
          Left = 20
          Top = 114
          Width = 872
          Height = 19
          Anchors = [akLeft, akTop, akRight]
          Caption = '一条一条发、收到答复才发下一条，所以这里测的是同步往返；数字里含本机调度开销。'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
      end
      object FCardBulkNote: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 334
        Width = 916
        Height = 310
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 2
        object FBulkNoteAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 10395294
          Pen.Color = 10395294
          Shape = stRectangle
        end
        object FBulkNoteTitle: TLabel
          Left = 20
          Top = 10
          Width = 160
          Height = 24
          Caption = '这是什么意思'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FMemoBulk: TMemo
          AlignWithMargins = True
          Left = 20
          Top = 44
          Width = 880
          Height = 252
          Margins.Left = 20
          Margins.Top = 44
          Margins.Right = 16
          Margins.Bottom = 14
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 4210752
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          Lines.Strings = (
            '压测只开一条连接，一条一条地打，得到的是"单连接同步往返"能力。')
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
    object FTabConsole: TTabSheet
      TabVisible = False
      Caption = '命令台'
      object FCardCmd: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 12
        Width = 916
        Height = 132
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 0
        Align = alTop
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCmdAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 12607488
          Pen.Color = 12607488
          Shape = stRectangle
        end
        object FCmdTitle: TLabel
          Left = 20
          Top = 10
          Width = 160
          Height = 24
          Caption = '手打一条命令'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FCapCmdName: TLabel
          Left = 20
          Top = 50
          Width = 34
          Height = 19
          Caption = '命令'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdCmd: TEdit
          Left = 62
          Top = 46
          Width = 240
          Height = 28
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = 'suite/echo'
          OnKeyPress = CmdKeyPress
        end
        object FCapPayload: TLabel
          Left = 320
          Top = 50
          Width = 34
          Height = 19
          Caption = '载荷'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdPayload: TEdit
          Left = 362
          Top = 46
          Width = 220
          Height = 28
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '你好，ZNet'
          OnKeyPress = CmdKeyPress
        end
        object FBtnSend: TButton
          Left = 594
          Top = 44
          Width = 96
          Height = 32
          Caption = '发送'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          TabOrder = 2
          OnClick = BtnSendClick
        end
        object FHintCmd: TLabel
          Left = 20
          Top = 90
          Width = 872
          Height = 19
          Anchors = [akLeft, akTop, akRight]
          Caption = '可用：suite/echo · suite/time · suite/upper · suite/add（载荷写两个数字，空格分开）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -14
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
      end
      object FCardSess: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 156
        Width = 916
        Height = 488
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 1
        object FSessAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 10395294
          Pen.Color = 10395294
          Shape = stRectangle
        end
        object FSessTitle: TLabel
          Left = 20
          Top = 10
          Width = 160
          Height = 24
          Caption = '会话'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FMemoCmd: TMemo
          AlignWithMargins = True
          Left = 20
          Top = 44
          Width = 880
          Height = 430
          Margins.Left = 20
          Margins.Top = 44
          Margins.Right = 16
          Margins.Bottom = 14
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 4210752
          Font.Height = -14
          Font.Name = 'Consolas'
          Font.Style = []
          Lines.Strings = (
            '')
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
    object FTabAbout: TTabSheet
      TabVisible = False
      Caption = '关于'
      object FCardAbout: TPanel
        AlignWithMargins = True
        Left = 12
        Top = 12
        Width = 916
        Height = 630
        Margins.Left = 12
        Margins.Top = 12
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        BevelOuter = bvNone
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FAboutAccent: TShape
          Left = 0
          Top = 0
          Width = 4
          Height = 36
          Brush.Color = 12607488
          Pen.Color = 12607488
          Shape = stRectangle
        end
        object FAboutTitle: TLabel
          Left = 20
          Top = 10
          Width = 240
          Height = 24
          Caption = '这个窗口是什么'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -17
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
        end
        object FMemoAbout: TMemo
          AlignWithMargins = True
          Left = 20
          Top = 44
          Width = 880
          Height = 572
          Margins.Left = 20
          Margins.Top = 44
          Margins.Right = 16
          Margins.Bottom = 14
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 4210752
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          Lines.Strings = (
            '1400 · ZNet 套件'
            ''
            '这不是文档，是一个能点的窗口：左边五个页签各自干一件事，'
            '服务端和客户端都跑在这一个进程里，所以不用开两个 exe。'
            ''
            '怎么点：'
            '  1) 回环链路 → 启动监听 → 连接本机 → 发一条'
            '  2) 批量吞吐 → 次数填 200 → 开始（进度条走完看结果）'
            '  3) 命令台 → 命令写 suite/add、载荷写 "3 4" → 发送'
            ''
            '界面全部来自 _1400_ZNetSuiteForm.dfm，没有一行建控件的代码；'
            '窗口可以自由拖动、放大，控件跟着走（anchor）。'
            ''
            '退出时会在 exe 同目录留下：'
            '  _1400_ZNetSuite_run.log   这次运行的起止时间和截图名'
            '  _1400_ZNetSuite_screen.png 关闭前最后一帧')
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
  end
end
