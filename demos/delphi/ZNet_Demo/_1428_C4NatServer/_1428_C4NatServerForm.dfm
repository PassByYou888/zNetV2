object FormC4NatServer: TFormC4NatServer
  Left = 0
  Top = 0
  Caption = 'ZNet 内网命令网关 · 公网侧（1428）'
  ClientHeight = 900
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
  Constraints.MinWidth = 900
  Constraints.MinHeight = 780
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
      Width = 260
      Height = 34
      Caption = '内网命令网关 · 公网侧'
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
      Width = 700
      Height = 20
      Caption = '10111 后面没有本地服务：三个命令全靠隧道送到 1429 执行，再把回包带回来'
      Font.Charset = DEFAULT_CHARSET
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
      Width = 40
      Height = 22
      Anchors = [akTop, akRight]
      Caption = '1428'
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
    Top = 868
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
      Width = 200
      Height = 18
      Caption = '1428 · 公网侧 · 内网命令网关'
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
  object FCardEnd: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 176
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
    object FCardEndAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardEndTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 17
      Caption = '穿透端点'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardEndBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 134
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapListen: TLabel
        Left = 0
        Top = 10
        Width = 56
        Height = 20
        Caption = '隧道口'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdListen: TEdit
        Left = 64
        Top = 6
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '10110'
      end
      object FCapVisit: TLabel
        Left = 190
        Top = 10
        Width = 56
        Height = 20
        Caption = '访客口'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdVisit: TEdit
        Left = 254
        Top = 6
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '10111'
      end
      object FCapName: TLabel
        Left = 380
        Top = 10
        Width = 56
        Height = 20
        Caption = '映射名'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdName: TEdit
        Left = 444
        Top = 6
        Width = 150
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 2
        Text = 'gw'
      end
      object FBtnStart: TButton
        Left = 610
        Top = 4
        Width = 150
        Height = 36
        Caption = '启动穿透端点'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 3
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 770
        Top = 4
        Width = 90
        Height = 36
        Caption = '停止'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 4
        OnClick = BtnStopClick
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
        Width = 100
        Height = 22
        Caption = '还没启动'
        Font.Charset = DEFAULT_CHARSET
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
        Width = 500
        Height = 20
        Caption = '映射名必须与 1429 填的一致。先起这里，再让 1429 挂上来。'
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
  object FCardCall: TPanel
    Left = 16
    Top = 276
    Width = 1088
    Height = 168
    Margins.Left = 16
    Margins.Top = 0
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
    object FCardCallAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardCallTitle: TLabel
      Left = 20
      Top = 12
      Width = 140
      Height = 17
      Caption = '发一条命令下去'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardCallBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 108
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapCmd: TLabel
        Left = 0
        Top = 10
        Width = 40
        Height = 20
        Caption = '命令'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FCbCmd: TComboBox
        Left = 44
        Top = 4
        Width = 170
        Height = 28
        Style = csDropDownList
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ItemIndex = 0
        ParentFont = False
        TabOrder = 0
        Text = 'echo 回声'
        Items.Strings = (
          'echo 回声'
          'stat 内网状态'
          'time 内网时间')
      end
      object FCapText: TLabel
        Left = 230
        Top = 10
        Width = 40
        Height = 20
        Caption = '内容'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdText: TEdit
        Left = 274
        Top = 4
        Width = 176
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '你好，内网'
      end
      object FBtnSend: TButton
        Left = 456
        Top = 2
        Width = 150
        Height = 36
        Caption = '穿隧道发一条'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 2
        OnClick = BtnSendClick
      end
      object FBtnBatch: TButton
        Left = 614
        Top = 2
        Width = 165
        Height = 36
        Caption = '连发 20 次测往返'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 3
        OnClick = BtnBatchClick
      end
      object FCapReply: TLabel
        Left = 0
        Top = 56
        Width = 40
        Height = 18
        Caption = '回包'
        Font.Charset = DEFAULT_CHARSET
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
        Width = 130
        Height = 30
        Caption = '还没有调用'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -21
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
    end
  end
  object FCardLat: TPanel
    Left = 16
    Top = 438
    Width = 1088
    Height = 140
    Margins.Left = 16
    Margins.Top = 0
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
    object FCardLatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardLatTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 17
      Caption = '往返统计'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardLatBody: TPanel
      Left = 20
      Top = 42
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 86
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FStatGrid: TGridPanel
        Left = 0
        Top = 0
        Width = 1052
        Height = 56
        Anchors = [akLeft, akTop, akRight]
        BevelOuter = bvNone
        ColumnCollection = <
          item
            Value = 25.000000000000000000
          end
          item
            Value = 25.000000000000000000
          end
          item
            Value = 25.000000000000000000
          end
          item
            Value = 25.000000000000000000
          end>
        ControlCollection = <
          item
            Column = 0
            Control = FCapLast
            Row = 0
          end
          item
            Column = 1
            Control = FCapAvg
            Row = 0
          end
          item
            Column = 2
            Control = FCapMin
            Row = 0
          end
          item
            Column = 3
            Control = FCapMax
            Row = 0
          end
          item
            Column = 0
            Control = FValLast
            Row = 1
          end
          item
            Column = 1
            Control = FValAvg
            Row = 1
          end
          item
            Column = 2
            Control = FValMin
            Row = 1
          end
          item
            Column = 3
            Control = FValMax
            Row = 1
          end>
        RowCollection = <
          item
            Value = 35.000000000000000000
          end
          item
            Value = 65.000000000000000000
          end>
        TabOrder = 0
        object FCapLast: TLabel
          Left = 0
          Top = 0
          Width = 263
          Height = 19
          Align = alClient
          Caption = '最近一次'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 56
          ExplicitHeight = 18
        end
        object FCapAvg: TLabel
          Left = 263
          Top = 0
          Width = 263
          Height = 19
          Align = alClient
          Caption = '平均'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 28
          ExplicitHeight = 18
        end
        object FCapMin: TLabel
          Left = 526
          Top = 0
          Width = 263
          Height = 19
          Align = alClient
          Caption = '最快'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 28
          ExplicitHeight = 18
        end
        object FCapMax: TLabel
          Left = 789
          Top = 0
          Width = 263
          Height = 19
          Align = alClient
          Caption = '最慢'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 28
          ExplicitHeight = 18
        end
        object FValLast: TLabel
          Left = 0
          Top = 19
          Width = 263
          Height = 37
          Align = alClient
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 31
        end
        object FValAvg: TLabel
          Left = 263
          Top = 19
          Width = 263
          Height = 37
          Align = alClient
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 31
        end
        object FValMin: TLabel
          Left = 526
          Top = 19
          Width = 263
          Height = 37
          Align = alClient
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 31
        end
        object FValMax: TLabel
          Left = 789
          Top = 19
          Width = 263
          Height = 37
          Align = alClient
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -24
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 31
        end
      end
      object FCapNote: TLabel
        Left = 0
        Top = 56
        Width = 700
        Height = 20
        Caption = '这些数字是“访客 -> 公网口 -> 隧道 -> 内网 -> 回程”的完整往返，不是本地回环。'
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
    Top = 578
    Width = 1088
    Height = 278
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 12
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
      Brush.Color = 14935529
      Pen.Color = 14935529
      Shape = stRectangle
    end
    object FCardLogTitle: TLabel
      Left = 20
      Top = 12
      Width = 90
      Height = 17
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
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      Width = 1052
      Height = 236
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
        Height = 236
        Align = alClient
        BorderStyle = bsNone
        Color = 16579836
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -15
        Font.Name = 'Consolas'
        Font.Style = []
        ParentFont = False
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
      end
    end
  end
end
