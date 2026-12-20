object FormJobClient: TFormJobClient
  Left = 0
  Top = 0
  Caption = 'ZNet 远程任务队列 · 派活端（1431）'
  ClientHeight = 980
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
  Constraints.MinWidth = 940
  Constraints.MinHeight = 820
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
      Width = 280
      Height = 34
      Caption = '远程任务队列 · 派活端'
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
      Width = 760
      Height = 20
      Caption = '这个窗口不干活：它只派任务，然后隔一会儿问一次对端“板子现在什么样”'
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
      Caption = '1431'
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
    Top = 948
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
      Width = 210
      Height = 18
      Caption = '1431 · 派活端 · 只派活，不干活'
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
  object FCardLog: TPanel
    Left = 16
    Top = 836
    Width = 1088
    Height = 100
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 12
    Align = alBottom
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 2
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
      Width = 60
      Height = 17
      Caption = '事件'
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
      Height = 58
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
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
        Height = 58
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
  object FCardStat: TPanel
    Left = 16
    Top = 702
    Width = 1088
    Height = 131
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 0
    Align = alBottom
    AlignWithMargins = True
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 3
    object FCardStatAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardStatTitle: TLabel
      Left = 20
      Top = 12
      Width = 100
      Height = 17
      Caption = '这轮派活的账'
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
      Height = 80
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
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
        Height = 58
        Anchors = [akLeft, akTop, akRight]
        BevelOuter = bvNone
        ColumnCollection = <
          item
            Value = 33.330000000000000000
          end
          item
            Value = 33.330000000000000000
          end
          item
            Value = 33.340000000000000000
          end>
        ControlCollection = <
          item
            Column = 0
            Control = FCapSub
            Row = 0
          end
          item
            Column = 1
            Control = FCapDone
            Row = 0
          end
          item
            Column = 2
            Control = FCapRtt
            Row = 0
          end
          item
            Column = 0
            Control = FValSub
            Row = 1
          end
          item
            Column = 1
            Control = FValDone
            Row = 1
          end
          item
            Column = 2
            Control = FValRtt
            Row = 1
          end>
        RowCollection = <
          item
            Value = 34.000000000000000000
          end
          item
            Value = 66.000000000000000000
          end>
        TabOrder = 0
        object FCapSub: TLabel
          Left = 0
          Top = 0
          Width = 350
          Height = 19
          Align = alClient
          Caption = '板上任务'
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
        object FCapDone: TLabel
          Left = 350
          Top = 0
          Width = 350
          Height = 19
          Align = alClient
          Caption = '已完成'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 42
          ExplicitHeight = 18
        end
        object FCapRtt: TLabel
          Left = 700
          Top = 0
          Width = 352
          Height = 19
          Align = alClient
          Caption = '看板一问一答'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
          ExplicitWidth = 84
          ExplicitHeight = 18
        end
        object FValSub: TLabel
          Left = 0
          Top = 15
          Width = 350
          Height = 33
          Align = alClient
          Caption = '0'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -27
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 35
        end
        object FValDone: TLabel
          Left = 350
          Top = 15
          Width = 350
          Height = 33
          Align = alClient
          Caption = '0'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -27
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 35
        end
        object FValRtt: TLabel
          Left = 700
          Top = 15
          Width = 352
          Height = 33
          Align = alClient
          Caption = '—'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -27
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Transparent = True
          ExplicitWidth = 19
          ExplicitHeight = 35
        end
      end
      object FCapNote: TLabel
        Left = 0
        Top = 56
        Width = 1052
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '“板上任务”和“已完成”都来自对端回报；“一问一答”含两端定时器节拍（本机 16 ms 一跳），网络本身不到 1 ms。'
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
  object FCardLink: TPanel
    Left = 16
    Top = 88
    Width = 1088
    Height = 168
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
    object FCardLinkAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardLinkTitle: TLabel
      Left = 20
      Top = 12
      Width = 100
      Height = 17
      Caption = '连上工作端'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardLinkBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 106
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapHost: TLabel
        Left = 0
        Top = 12
        Width = 28
        Height = 20
        Caption = '地址'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdHost: TEdit
        Left = 44
        Top = 8
        Width = 150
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
        Left = 210
        Top = 12
        Width = 28
        Height = 20
        Caption = '端口'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPort: TEdit
        Left = 254
        Top = 8
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '10120'
      end
      object FBtnLink: TButton
        Left = 390
        Top = 6
        Width = 110
        Height = 36
        Caption = '连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 2
        OnClick = BtnLinkClick
      end
      object FBtnCut: TButton
        Left = 510
        Top = 6
        Width = 90
        Height = 36
        Caption = '断开'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 3
        OnClick = BtnCutClick
      end
      object FDot: TShape
        Left = 2
        Top = 62
        Width = 12
        Height = 12
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stCircle
      end
      object FState: TLabel
        Left = 22
        Top = 58
        Width = 1030
        Height = 22
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '还没连'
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
        Top = 84
        Width = 1030
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '同一台机器上开两个窗口，就是两台机器：这里的每次派活都要过一遍网络。'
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
  object FCardSend: TPanel
    Left = 16
    Top = 248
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
    TabOrder = 5
    object FCardSendAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardSendTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 17
      Caption = '派活'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardSendBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 78
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCapCount: TLabel
        Left = 0
        Top = 12
        Width = 56
        Height = 20
        Caption = '每次派'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdCount: TEdit
        Left = 64
        Top = 8
        Width = 70
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 0
        Text = '8'
      end
      object FCapWork: TLabel
        Left = 160
        Top = 12
        Width = 70
        Height = 20
        Caption = '每个工时'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdMin: TEdit
        Left = 234
        Top = 8
        Width = 80
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 1
        Text = '600'
      end
      object FCapDash: TLabel
        Left = 322
        Top = 12
        Width = 20
        Height = 20
        Caption = '到'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdMax: TEdit
        Left = 346
        Top = 8
        Width = 80
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 2
        Text = '1200'
      end
      object FBtnSend: TButton
        Left = 440
        Top = 6
        Width = 120
        Height = 36
        Caption = '派一批任务'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 3
        OnClick = BtnSendClick
      end
      object FBtnCancel: TButton
        Left = 568
        Top = 6
        Width = 150
        Height = 36
        Caption = '撤回一个排队的'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 4
        OnClick = BtnCancelClick
      end
      object FBtnClear: TButton
        Left = 726
        Top = 6
        Width = 110
        Height = 36
        Caption = '清空板子'
        Enabled = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        TabOrder = 5
        OnClick = BtnClearClick
      end
      object FCapSendHint: TLabel
        Left = 0
        Top = 56
        Width = 1052
        Height = 20
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = '工时按区间随机，服务端照着这个数真等那么久；一次派一批、并发 3，就能看见排队的滋味。'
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
  object FCardBoard: TPanel
    Left = 16
    Top = 380
    Width = 1088
    Height = 322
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
    TabOrder = 6
    object FCardBoardAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardBoardTitle: TLabel
      Left = 20
      Top = 12
      Width = 240
      Height = 17
      Caption = '对端板子（每 100 ms 问一次）'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardBoardBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 280
      Margins.Left = 20
      Margins.Top = 42
      Margins.Right = 16
      Margins.Bottom = 0
      Align = alClient
      AlignWithMargins = True
      BevelOuter = bvNone
      BorderStyle = bsNone
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FPaint: TPaintBox
        Left = 0
        Top = 0
        Width = 1052
        Height = 280
        Align = alClient
        OnPaint = PaintBoard
      end
    end
  end
end
