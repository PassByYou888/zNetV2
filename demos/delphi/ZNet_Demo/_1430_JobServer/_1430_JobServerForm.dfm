object FormJobServer: TFormJobServer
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
      Width = 520
      Height = 34
      Font.Charset = DEFAULT_CHARSET
      AutoSize = False
      Caption = '远程任务队列 · 工作端'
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
      Caption = '任务从派活端来：这里排队、限流、执行、记账，板上每个数字都是真的'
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
      Caption = '1430'
      Font.Color = 12607488
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
  end
  object FCardDeskBox: TPanel
    Left = 16
    Top = 88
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
    object FCardDeskAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 12607488
      Pen.Color = 12607488
      Shape = stRectangle
    end
    object FCardDeskTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '工作台'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardDeskBody: TPanel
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
      object FCapPort: TLabel
        Left = 0
        Top = 12
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '监听端口'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdPort: TEdit
        Text = '10120'
        Left = 74
        Top = 8
        Width = 110
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FCapConc: TLabel
        Left = 200
        Top = 12
        Width = 70
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '同时执行'
        Font.Color = 9211020
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FEdConc: TEdit
        Text = '3'
        Left = 274
        Top = 8
        Width = 70
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
      end
      object FBtnStart: TButton
        Left = 370
        Top = 6
        Width = 110
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '起服务'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        OnClick = BtnStartClick
      end
      object FBtnStop: TButton
        Left = 490
        Top = 6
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
      object FBtnClear: TButton
        Left = 590
        Top = 6
        Width = 110
        Height = 36
        Font.Charset = DEFAULT_CHARSET
        Caption = '清空板子'
        Font.Color = 2105376
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        OnClick = BtnClearClick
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
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '还没起服务'
        Font.Color = 5921370
        Font.Height = -16
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
      object FHint: TLabel
        Left = 22
        Top = 84
        Width = 1030
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '并发上限决定同一时刻能有几个任务在跑，其余的在左边排队。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
    end
  end
  object FCardBoardBox: TPanel
    Left = 16
    Top = 250
    Width = 1088
    Height = 160
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardBoardAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 32976
      Pen.Color = 32976
      Shape = stRectangle
    end
    object FCardBoardTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '任务看板'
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
      Height = 118
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
    end
  end
  object FCardFlowBox: TPanel
    Left = 16
    Top = 470
    Width = 1088
    Height = 122
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FCardFlowAccent: TShape
      Left = 0
      Top = 0
      Width = 4
      Height = 42
      Brush.Color = 4168260
      Pen.Color = 4168260
      Shape = stRectangle
    end
    object FCardFlowTitle: TLabel
      Left = 20
      Top = 12
      Width = 40
      Height = 20
      Caption = '吞吐'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -17
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FCardFlowBody: TPanel
      Left = 20
      Top = 42
      Width = 1052
      Height = 80
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCapDone: TLabel
        Left = 0
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '已完成'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValDone: TLabel
        Left = 0
        Top = 20
        Width = 160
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
      object FCapAvg: TLabel
        Left = 200
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '平均耗时'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValAvg: TLabel
        Left = 200
        Top = 20
        Width = 200
        Height = 32
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '—'
        Font.Color = 2105376
        Font.Height = -27
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCapPeak: TLabel
        Left = 400
        Top = 0
        Width = 120
        Height = 18
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '峰值并发'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
      end
      object FValPeak: TLabel
        Left = 400
        Top = 20
        Width = 160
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
        Top = 56
        Width = 1052
        Height = 20
        Font.Charset = DEFAULT_CHARSET
        AutoSize = False
        Caption = '平均耗时统计的是任务真的被占用的时间，不含排队等待。'
        Font.Color = 9211020
        Font.Height = -15
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Transparent = True
        AutoSize = False
      end
    end
  end
  object FCardLogBox: TPanel
    Left = 16
    Top = 604
    Width = 1088
    Height = 128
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
      Height = 86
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
        Height = 86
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
      Caption = '1430 · 工作端 · 任务在这里被真正执行'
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

