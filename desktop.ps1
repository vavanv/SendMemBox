param([switch]$Check)

# Native Windows workspace for SendMemBox. WPF owns presentation, while the
# local JavaScript process owns project validation, note revisions, and searches.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, System.Windows.Forms

$window = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SendMemBox" Width="1110" Height="840" MinWidth="840" MinHeight="720"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource Canvas}"
        FontFamily="Segoe UI" FontSize="14" Foreground="{DynamicResource Ink}" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
    </Style>
    <Style TargetType="Label">
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="Padding" Value="0,3"/>
    </Style>
    <ControlTemplate x:Key="ScrollPageChrome" TargetType="RepeatButton">
      <Border Background="Transparent"/>
    </ControlTemplate>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="12"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Border Background="{DynamicResource Canvas}">
              <Track x:Name="PART_Track" Orientation="{TemplateBinding Orientation}" Minimum="{TemplateBinding Minimum}"
                Maximum="{TemplateBinding Maximum}" ViewportSize="{TemplateBinding ViewportSize}"
                Value="{Binding Value, RelativeSource={RelativeSource TemplatedParent}, Mode=TwoWay}">
                <Track.DecreaseRepeatButton>
                  <RepeatButton x:Name="PageBack" Template="{StaticResource ScrollPageChrome}" Command="{x:Static ScrollBar.PageUpCommand}" Focusable="False"/>
                </Track.DecreaseRepeatButton>
                <Track.Thumb>
                  <Thumb MinWidth="8" MinHeight="14">
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border x:Name="ThumbFrame" Background="{DynamicResource Stroke}" Margin="2" CornerRadius="3"/>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="ThumbFrame" Property="Background" Value="{DynamicResource Focus}"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
                <Track.IncreaseRepeatButton>
                  <RepeatButton x:Name="PageForward" Template="{StaticResource ScrollPageChrome}" Command="{x:Static ScrollBar.PageDownCommand}" Focusable="False"/>
                </Track.IncreaseRepeatButton>
              </Track>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="Orientation" Value="Vertical">
                <Setter TargetName="PART_Track" Property="IsDirectionReversed" Value="True"/>
              </Trigger>
              <Trigger Property="Orientation" Value="Horizontal">
                <Setter TargetName="PageBack" Property="Command" Value="{x:Static ScrollBar.PageLeftCommand}"/>
                <Setter TargetName="PageForward" Property="Command" Value="{x:Static ScrollBar.PageRightCommand}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/>
          <Setter Property="Height" Value="14"/>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Padding" Value="8,4"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Stroke}"/>
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="Background" Value="{DynamicResource Surface}"/>
      <Setter Property="CaretBrush" Value="{DynamicResource Ink}"/>
      <Setter Property="SelectionBrush" Value="{DynamicResource Focus}"/>
      <Setter Property="SelectionOpacity" Value="0.42"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="InputFrame" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}">
              <ScrollViewer x:Name="PART_ContentHost"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="InputFrame" Property="BorderBrush" Value="{DynamicResource Focus}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="InputFrame" Property="Opacity" Value="0.60"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <ControlTemplate x:Key="ActionChrome" TargetType="ButtonBase">
      <Border x:Name="ActionFrame" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
              BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
        <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"
                          VerticalAlignment="Center" RecognizesAccessKey="True"/>
      </Border>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter TargetName="ActionFrame" Property="Background" Value="{DynamicResource Selected}"/>
        </Trigger>
        <Trigger Property="IsKeyboardFocused" Value="True">
          <Setter TargetName="ActionFrame" Property="BorderBrush" Value="{DynamicResource Focus}"/>
        </Trigger>
        <Trigger Property="IsPressed" Value="True">
          <Setter TargetName="ActionFrame" Property="Opacity" Value="0.78"/>
        </Trigger>
        <Trigger Property="IsEnabled" Value="False">
          <Setter TargetName="ActionFrame" Property="Opacity" Value="0.50"/>
        </Trigger>
      </ControlTemplate.Triggers>
    </ControlTemplate>
    <Style TargetType="Button">
      <Setter Property="Padding" Value="12,5"/>
      <Setter Property="MinHeight" Value="30"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Background" Value="{DynamicResource Control}"/>
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Stroke}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template" Value="{StaticResource ActionChrome}"/>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Padding" Value="13,6"/>
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TabItem">
            <Border x:Name="TabFrame" Background="{DynamicResource Control}" BorderBrush="{DynamicResource Divider}"
                    BorderThickness="1" Margin="0,0,3,0" Padding="{TemplateBinding Padding}">
              <ContentPresenter ContentSource="Header"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="TabFrame" Property="Background" Value="{DynamicResource Surface}"/>
                <Setter TargetName="TabFrame" Property="BorderBrush" Value="{DynamicResource Focus}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="Background" Value="{DynamicResource Control}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Stroke}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid x:Name="FilterField">
              <ToggleButton Focusable="False" Template="{StaticResource ActionChrome}" Background="{TemplateBinding Background}"
                            BorderBrush="{TemplateBinding BorderBrush}"
                            IsChecked="{Binding IsDropDownOpen, RelativeSource={RelativeSource TemplatedParent}, Mode=TwoWay}"/>
              <Grid IsHitTestVisible="False" Margin="9,0">
                <ContentPresenter Content="{TemplateBinding SelectionBoxItem}" VerticalAlignment="Center" Margin="0,0,17,0"/>
                <Path Data="M 0 0 L 4 4 L 8 0" Stroke="{DynamicResource Ink}" StrokeThickness="1.4"
                      HorizontalAlignment="Right" VerticalAlignment="Center"/>
              </Grid>
              <Popup x:Name="PART_Popup" IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom">
                <Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Stroke}" BorderThickness="1"
                        MinWidth="{Binding ActualWidth, ElementName=FilterField}">
                  <ScrollViewer MaxHeight="{TemplateBinding MaxDropDownHeight}">
                    <ItemsPresenter KeyboardNavigation.DirectionalNavigation="Contained"/>
                  </ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="Padding" Value="8,5"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBoxItem">
            <Border x:Name="OptionFrame" Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsHighlighted" Value="True">
                <Setter TargetName="OptionFrame" Property="Background" Value="{DynamicResource Selected}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ListBox">
      <Setter Property="BorderBrush" Value="{DynamicResource Divider}"/>
      <Setter Property="Background" Value="{DynamicResource Surface}"/>
      <Setter Property="Foreground" Value="{DynamicResource Ink}"/>
      <Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Disabled"/>
      <Setter Property="ItemContainerStyle">
        <Setter.Value>
          <Style TargetType="ListBoxItem">
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="ListBoxItem">
                  <Border x:Name="RowFrame" Background="Transparent" Padding="{TemplateBinding Padding}">
                    <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsSelected" Value="True">
                      <Setter TargetName="RowFrame" Property="Background" Value="{DynamicResource Selected}"/>
                    </Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </Setter.Value>
      </Setter>
      <Setter Property="ItemTemplate">
        <Setter.Value>
          <DataTemplate>
            <StackPanel>
              <TextBlock Text="{Binding title}" TextWrapping="Wrap" MaxHeight="62" FontWeight="SemiBold"/>
              <TextBlock Text="{Binding subtitle}" ToolTip="{Binding subtitle}" Margin="0,4,0,0"
                         Foreground="{DynamicResource Muted}" TextTrimming="CharacterEllipsis" FontSize="12"/>
            </StackPanel>
          </DataTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <DockPanel Background="{DynamicResource Canvas}">
    <Border x:Name="HeaderBar" DockPanel.Dock="Top" Background="{DynamicResource Header}"
            BorderBrush="{DynamicResource Divider}" BorderThickness="0,0,0,1" Padding="25,17">
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
        <StackPanel>
          <TextBlock Text="SendMemBox" Foreground="{DynamicResource HeaderInk}" FontSize="27" FontWeight="SemiBold"/>
          <DockPanel Margin="0,4,14,0">
            <TextBlock x:Name="ProjectName" DockPanel.Dock="Left" Foreground="{DynamicResource HeaderInk}"
                       FontWeight="SemiBold" Visibility="Collapsed" Margin="0,0,10,0" MaxWidth="245"
                       TextTrimming="CharacterEllipsis"/>
            <TextBlock x:Name="ProjectPath" Text="Choose a saved project or add a new one." Foreground="{DynamicResource HeaderMuted}"
                       TextTrimming="CharacterEllipsis"/>
          </DockPanel>
        </StackPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
          <Button x:Name="SwitchTheme" Width="34" Height="30" Margin="0,0,8,0" Padding="0"
                  Background="Transparent" BorderBrush="Transparent" HorizontalContentAlignment="Center">
            <Grid Width="20" Height="20" IsHitTestVisible="False">
              <Path x:Name="MoonIcon" Stroke="{DynamicResource HeaderInk}" StrokeThickness="1.6"
                    StrokeLineJoin="Round" Data="M 10.3,2.4 A 7.7,7.7 0 1 0 17.6,12.1 C 12.7,13.7 7.8,8.7 10.3,2.4 Z"/>
              <Path x:Name="SunIcon" Visibility="Collapsed" Stroke="{DynamicResource HeaderInk}" StrokeThickness="1.6"
                    StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                    Data="M 10,6.5 A 3.5,3.5 0 1 1 10,13.5 A 3.5,3.5 0 1 1 10,6.5 M 10,2 L 10,4 M 10,16 L 10,18 M 2,10 L 4,10 M 16,10 L 18,10 M 4.3,4.3 L 5.7,5.7 M 14.3,14.3 L 15.7,15.7 M 15.7,4.3 L 14.3,5.7 M 5.7,14.3 L 4.3,15.7"/>
            </Grid>
          </Button>
          <Button x:Name="AddProject" Content="Add new" Margin="0,0,8,0"/>
          <Button x:Name="ChooseProject" Content="Choose project"/>
        </StackPanel>
      </Grid>
    </Border>
    <Border DockPanel.Dock="Bottom" Padding="24,10" Background="{DynamicResource Footer}"
            BorderBrush="{DynamicResource Divider}" BorderThickness="0,1,0,0">
      <TextBlock x:Name="StatusText" Text="Choose a project to get started." TextWrapping="Wrap"
                 AutomationProperties.Name="SendMemBox status"/>
    </Border>
    <TabControl x:Name="WorkspaceTabs" Margin="22,17" Background="{DynamicResource Surface}"
                BorderBrush="{DynamicResource Divider}" IsEnabled="False">
      <TabItem Header="Decisions">
        <Grid Margin="18">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <DockPanel Margin="0,0,0,13" LastChildFill="True">
            <Button x:Name="NewNote" Content="New decision" DockPanel.Dock="Right"/>
            <Button x:Name="ReloadNotes" Content="Refresh" DockPanel.Dock="Right" Margin="8,0,14,0"/>
            <Button x:Name="SearchNotes" Content="Search" DockPanel.Dock="Right" Margin="8,0,0,0"/>
            <TextBox x:Name="NoteQuery" Height="32" MaxLength="300" AutomationProperties.Name="Decision keywords"/>
          </DockPanel>
          <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="2*" MinWidth="220"/><ColumnDefinition Width="16"/><ColumnDefinition Width="3*" MinWidth="350"/>
            </Grid.ColumnDefinitions>
            <DockPanel>
              <TextBlock DockPanel.Dock="Top" x:Name="NoteHeading" Text="Recent decisions" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,8"/>
              <ListBox x:Name="NoteList" AutomationProperties.Name="Decision results"/>
            </DockPanel>
            <GridSplitter Grid.Column="1" Width="5" HorizontalAlignment="Center" Background="{DynamicResource Divider}"/>
            <Border Grid.Column="2" Background="{DynamicResource Editor}" BorderBrush="{DynamicResource Divider}" BorderThickness="1" Padding="15">
              <DockPanel>
                <DockPanel DockPanel.Dock="Bottom" Margin="0,11,0,0">
                  <Button x:Name="SaveNote" DockPanel.Dock="Right" Content="Save decision" FontWeight="SemiBold"
                          Background="{DynamicResource Accent}" BorderBrush="{DynamicResource Focus}" IsEnabled="False"/>
                  <TextBlock x:Name="RevisionText" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,8,0" FontSize="12"/>
                </DockPanel>
                <ScrollViewer x:Name="EditorScroll" VerticalScrollBarVisibility="Auto">
                  <StackPanel>
                    <TextBlock x:Name="EditorHeading" Text="Decision editor" FontSize="19" FontWeight="SemiBold" Margin="0,0,0,10"/>
                    <Label Content="_Decision" Target="{Binding ElementName=DecisionText}"/>
                    <TextBox x:Name="DecisionText" MaxLength="600" Height="52" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
                    <Label Content="_Reason" Target="{Binding ElementName=ReasonText}" Margin="0,5,0,0"/>
                    <TextBox x:Name="ReasonText" MaxLength="1800" Height="78" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/>
                    <Grid Margin="0,5,0,0">
                      <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="3*"/><ColumnDefinition Width="12"/><ColumnDefinition Width="2*"/>
                      </Grid.ColumnDefinitions>
                      <StackPanel>
                        <Label Content="Re_ference (optional)" Target="{Binding ElementName=ReferenceText}"/>
                        <TextBox x:Name="ReferenceText" Height="32" MaxLength="240"/>
                      </StackPanel>
                      <StackPanel Grid.Column="2">
                        <Label Content="_Author" Target="{Binding ElementName=AuthorText}"/>
                        <TextBox x:Name="AuthorText" Height="32" MaxLength="80"/>
                      </StackPanel>
                    </Grid>
                  </StackPanel>
                </ScrollViewer>
              </DockPanel>
            </Border>
          </Grid>
        </Grid>
      </TabItem>
      <TabItem Header="Conversations">
        <Grid Margin="18">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <DockPanel Margin="0,0,0,13" LastChildFill="True">
            <Button x:Name="ReloadHistory" Content="Refresh" DockPanel.Dock="Right" Margin="8,0,0,0"/>
            <Button x:Name="SearchHistory" Content="Search" DockPanel.Dock="Right" Margin="8,0,0,0"/>
            <ComboBox x:Name="SpeakerFilter" DockPanel.Dock="Right" Width="120" Margin="8,0,0,0"
                      AutomationProperties.Name="Speaker filter" SelectedIndex="0">
              <ComboBoxItem Content="All speakers"/><ComboBoxItem Content="User"/><ComboBoxItem Content="Assistant"/>
            </ComboBox>
            <ComboBox x:Name="SourceFilter" DockPanel.Dock="Right" Width="125" Margin="8,0,0,0"
                      AutomationProperties.Name="Client filter" SelectedIndex="0">
              <ComboBoxItem Content="All clients"/><ComboBoxItem Content="Codex"/><ComboBoxItem Content="Claude Code"/>
            </ComboBox>
            <TextBox x:Name="HistoryQuery" Height="32" MaxLength="300" AutomationProperties.Name="Conversation keywords"/>
          </DockPanel>
          <Grid Grid.Row="1">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="2*" MinWidth="220"/><ColumnDefinition Width="16"/><ColumnDefinition Width="3*" MinWidth="350"/>
            </Grid.ColumnDefinitions>
            <DockPanel>
              <TextBlock DockPanel.Dock="Top" x:Name="HistoryListHeading" Text="Imported turns" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,8"/>
              <Button DockPanel.Dock="Bottom" x:Name="MoreHistory" Content="Load more" Visibility="Collapsed" Margin="0,8,0,0"/>
              <ListBox x:Name="HistoryList" AutomationProperties.Name="Conversation results">
                <ListBox.ItemTemplate>
                  <DataTemplate>
                    <StackPanel>
                      <TextBlock Text="{Binding title}" TextWrapping="Wrap" MaxHeight="62" FontWeight="SemiBold"/>
                      <DockPanel Margin="0,4,0,0" TextElement.Foreground="{DynamicResource Muted}" TextElement.FontSize="12">
                        <TextBlock DockPanel.Dock="Right" Text="{Binding timeLabel}" Margin="8,0,0,0"/>
                        <TextBlock Text="{Binding subtitle}" ToolTip="{Binding subtitle}" TextTrimming="CharacterEllipsis"/>
                      </DockPanel>
                    </StackPanel>
                  </DataTemplate>
                </ListBox.ItemTemplate>
              </ListBox>
            </DockPanel>
            <GridSplitter Grid.Column="1" Width="5" HorizontalAlignment="Center" Background="{DynamicResource Divider}"/>
            <DockPanel Grid.Column="2">
              <TextBlock x:Name="HistoryHeading" DockPanel.Dock="Top" Text="Imported dialogue" FontSize="16"
                         FontWeight="SemiBold" Margin="0,0,0,8"/>
              <TextBox x:Name="HistoryText" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                       AutomationProperties.Name="Dialogue preview"/>
            </DockPanel>
          </Grid>
        </Grid>
      </TabItem>
    </TabControl>
  </DockPanel>
</Window>
'@)

$controls = @{}
foreach ($name in 'HeaderBar','ProjectName','ProjectPath','AddProject','ChooseProject','SwitchTheme','MoonIcon','SunIcon','StatusText','WorkspaceTabs','NewNote','SearchNotes','ReloadNotes',
                  'NoteQuery','NoteHeading','NoteList','EditorHeading','EditorScroll','DecisionText','ReasonText','ReferenceText','AuthorText',
                  'RevisionText','SaveNote','SearchHistory','ReloadHistory','SpeakerFilter','SourceFilter','HistoryQuery','HistoryList',
                  'HistoryListHeading','MoreHistory','HistoryHeading','HistoryText') {
    $controls[$name] = $window.FindName($name)
    if ($null -eq $controls[$name]) {
        throw "Missing window control $name."
    }
}

$state = @{
    Root = $null
    Enrolled = $false
    NoteId = $null
    Revision = 0
    Baseline = ''
    SuppressSelection = $false
    SelectedItem = $null
    HistorySearch = ''
    HistoryNext = $null
    Theme = 'Light'
}

# Brush names describe their purpose, so the two palettes cover the same surfaces.
$palettes = @{
    Light = @{
        Canvas = '#F2F5F7'; Surface = '#FFFFFF'; Editor = '#F5F8F9'; Ink = '#192A38'; Muted = '#435C6D'
        Header = '#FBFDFE'; HeaderInk = '#192A38'; HeaderMuted = '#435C6D'; Footer = '#E5EEF1'
        Divider = '#D7E0E5'; Stroke = '#B9C8D0'; Control = '#E9EFF2'; Focus = '#427D7D'
        Accent = '#D8EBEC'; Selected = '#DCEBEE'
    }
    Dark = @{
        Canvas = '#121A21'; Surface = '#1A252E'; Editor = '#1F2D37'; Ink = '#E8EFF3'; Muted = '#ADC1CD'
        Header = '#101923'; HeaderInk = '#F1F7FA'; HeaderMuted = '#B4CAD6'; Footer = '#192630'
        Divider = '#364D5D'; Stroke = '#547181'; Control = '#253B49'; Focus = '#88CBC3'
        Accent = '#24504D'; Selected = '#344F60'
    }
}
$themeFile = Join-Path $env:SENDMEMBOX_HOME 'desktop-theme.txt'

# Treat a missing, unreadable, or unrecognized preference as the default theme.
function Read-DesktopTheme {
    try {
        $file = [IO.FileInfo]::new($themeFile)
        if ($file.Exists -and $file.Length -le 16) {
            $value = [IO.File]::ReadAllText($themeFile).Trim()
            if ($value -ceq 'Light' -or $value -ceq 'Dark') {
                return $value
            }
        }
    } catch {
        return 'Light'
    }
    return 'Light'
}

# DynamicResource bindings update the existing controls without resetting
# the current project, the selected tab, or any unsaved editor text.
function Set-DesktopTheme {
    param([ValidateSet('Light', 'Dark')][string]$Name)
    foreach ($entry in $palettes[$Name].GetEnumerator()) {
        $color = [Windows.Media.ColorConverter]::ConvertFromString($entry.Value)
        $brush = [Windows.Media.SolidColorBrush]::new($color)
        $brush.Freeze()
        $window.Resources[$entry.Key] = $brush
    }
    $state.Theme = $Name
    if ($Name -eq 'Dark') {
        $controls.SunIcon.Visibility = 'Visible'
        $controls.MoonIcon.Visibility = 'Collapsed'
        $label = 'Switch to Light theme'
    } else {
        $controls.SunIcon.Visibility = 'Collapsed'
        $controls.MoonIcon.Visibility = 'Visible'
        $label = 'Switch to Dark theme'
    }
    $controls.SwitchTheme.ToolTip = $label
    [Windows.Automation.AutomationProperties]::SetName($controls.SwitchTheme, $label)
}

# Publish the tiny preference atomically inside the existing private data folder.
function Save-DesktopTheme {
    $stage = $themeFile + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($stage, $state.Theme, [Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($themeFile)) {
            [IO.File]::Replace($stage, $themeFile, [NullString]::Value)
        } else {
            [IO.File]::Move($stage, $themeFile)
        }
    } finally {
        [IO.File]::Delete($stage)
    }
}

Set-DesktopTheme (Read-DesktopTheme)

# Run a narrowly scoped local operation with its selected workspace as cwd.
# JSON uses UTF-8 pipes so Unicode survives and note contents stay out of process arguments.
function Invoke-Memory {
    param([string]$Root, [string]$Action, [hashtable]$Body = @{})
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $env:SENDMEMBOX_DESKTOP_EXE
    $info.Arguments = "ui-data $Action"
    if ($env:SENDMEMBOX_DESKTOP_SOURCE) {
        $info.Arguments = '"' + $env:SENDMEMBOX_DESKTOP_SOURCE + '" ' + $info.Arguments
    }
    $info.WorkingDirectory = $Root
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::Start($info)
    try {
        $output = $process.StandardOutput.ReadToEndAsync()
        $errors = $process.StandardError.ReadToEndAsync()
        $bytes = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 5 -Compress))
        $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(20000)) {
            $process.Kill()
            throw 'The memory operation took too long.'
        }
        if ($process.ExitCode -ne 0) {
            $message = $errors.GetAwaiter().GetResult().Trim()
            if (-not $message) {
                $message = 'The memory operation failed.'
            }
            throw $message
        }
        $response = ConvertFrom-Json -InputObject ($output.GetAwaiter().GetResult())
        if ($response -is [array]) {
            foreach ($item in $response) {
                $item
            }
        } else {
            $response
        }
    } finally {
        $process.Dispose()
    }
}

# Show actionable errors in the window instead of sending note data to a log.
function Set-Status {
    param([string]$Message)
    $controls.StatusText.Text = $Message
}

# Collect the exact visible editor values for dirty checks and saving.
function Get-EditorNote {
    [ordered]@{
        decision = $controls.DecisionText.Text
        reason = $controls.ReasonText.Text
        reference = $controls.ReferenceText.Text
        author = $controls.AuthorText.Text
    }
}

# Confirm before replacing edited fields during navigation or window close.
function Confirm-Discard {
    param($Owner = $window)
    if ((Get-EditorNote | ConvertTo-Json -Compress) -ceq $state.Baseline) {
        return $true
    }
    return [Windows.MessageBox]::Show($Owner, 'Discard the changes in the editor?', 'Unsaved decision',
        'YesNo', 'Question', 'No') -eq 'Yes'
}

# Load a full current note or initialize a blank draft with a reusable ID.
function Set-Editor {
    param($Note)
    if ($null -eq $Note) {
        $state.NoteId = [Guid]::NewGuid().ToString()
        $state.Revision = 0
        $controls.EditorHeading.Text = 'New decision'
        $controls.RevisionText.Text = 'Draft'
    } else {
        $state.NoteId = $Note.id
        $state.Revision = $Note.rev
        $controls.EditorHeading.Text = 'Edit decision'
        $controls.RevisionText.Text = 'Revision ' + $Note.rev + ' | ' + $Note.recorded
    }
    $controls.DecisionText.Text = [string]$Note.decision
    $controls.ReasonText.Text = [string]$Note.reason
    $controls.ReferenceText.Text = [string]$Note.reference
    $controls.AuthorText.Text = [string]$Note.author
    $state.Baseline = Get-EditorNote | ConvertTo-Json -Compress
    $controls.SaveNote.IsEnabled = $state.Enrolled
}

# Render recent notes for a blank query, or use the existing FTS search.
function Refresh-Notes {
    $query = $controls.NoteQuery.Text.Trim()
    $action = 'recent'
    if ($query) {
        $action = 'search'
    }
    $notes = @(Invoke-Memory $state.Root $action @{query = $query})
    $items = @()
    foreach ($note in $notes) {
        $items += [pscustomobject]@{
            id = $note.id
            title = $note.decision
            subtitle = $note.author + ' | Revision ' + $note.rev
        }
    }
    $state.SuppressSelection = $true
    try {
        $controls.NoteList.ItemsSource = $items
        $selected = $items | Where-Object { $_.id -eq $state.NoteId } | Select-Object -First 1
        $controls.NoteList.SelectedItem = $selected
        $state.SelectedItem = $selected
    } finally {
        $state.SuppressSelection = $false
    }
    if ($query) {
        $controls.NoteHeading.Text = 'Matching decisions'
    } else {
        $controls.NoteHeading.Text = 'Recent decisions'
    }
    Set-Status ($items.Count.ToString() + ' decisions shown.')
}

# Replace all displayed results before switching to another verified project.
# An unenrolled or removed project leaves the editor inactive.
function Open-Project {
    param([string]$Root, [string]$Action = 'project', [switch]$RequireSaved)
    $project = @{ enrolled = $false; root = $null }
    if ($Root) {
        $project = Invoke-Memory $Root $Action
    }
    if ($RequireSaved -and -not $project.enrolled) {
        throw 'This project is unavailable. Remove its entry or select its original folder with Add new.'
    }
    $state.Enrolled = $project.enrolled
    $state.Root = $null
    $controls.ProjectName.Visibility = 'Collapsed'
    $controls.ProjectName.Text = ''
    $controls.ProjectPath.Text = 'Choose a saved project or add a new one.'
    $controls.ProjectPath.ToolTip = $null
    $controls.WorkspaceTabs.IsEnabled = $project.enrolled
    $controls.NoteQuery.Clear()
    $controls.HistoryQuery.Clear()
    $controls.SourceFilter.SelectedIndex = 0
    $controls.SpeakerFilter.SelectedIndex = 0
    $controls.NoteList.ItemsSource = @()
    $controls.HistoryList.ItemsSource = @()
    $controls.HistoryListHeading.Text = 'Imported turns'
    $controls.MoreHistory.Visibility = 'Collapsed'
    $state.HistorySearch = ''
    $state.HistoryNext = $null
    $controls.HistoryText.Clear()
    $controls.HistoryHeading.Text = 'Imported dialogue'
    Set-Editor $null
    if ($project.enrolled) {
        $state.Root = $project.root
        $controls.ProjectName.Text = $project.name + ' (open)'
        $controls.ProjectName.ToolTip = $project.name
        $controls.ProjectName.Visibility = 'Visible'
        $controls.ProjectPath.Text = $project.root
        $controls.ProjectPath.ToolTip = $project.root
        Refresh-Notes
        Refresh-History
        if ($project.decisions -eq 1) {
            Set-Status ('Opened ' + $project.name + '. 1 decision in its memory.')
        } else {
            Set-Status ('Opened ' + $project.name + '. ' + $project.decisions + ' decisions in its memory.')
        }
    } else {
        Set-Status 'Choose a saved project or use Add new to select a folder.'
    }
}

# Refresh the chooser from saved names and paths, independent of the current directory.
function Update-ProjectPicker {
    param($List, $Status, $Legacy)
    $catalog = Invoke-Memory $env:SENDMEMBOX_HOME 'projects'
    $projects = @($catalog.projects)
    $List.ItemsSource = @($projects | ForEach-Object {
        [pscustomobject]@{ id = $_.id; title = $_.name; subtitle = $_.root }
    })
    $Legacy.Visibility = 'Collapsed'
    if ($catalog.unlinked -gt 0) {
        $Legacy.Text = 'Older project memories were found. Use Add new and select the original folder to reconnect one.'
        $Legacy.Visibility = 'Visible'
    }
    if ($projects.Count -eq 0) {
        $Status.Text = 'No saved projects. Use Add new to select a project folder.'
    } else {
        $current = $List.Items | Where-Object { $_.subtitle -eq $state.Root } | Select-Object -First 1
        if ($null -ne $current) {
            $List.SelectedItem = $current
        } else {
            $List.SelectedIndex = 0
        }
    }
}

# Open a themed picker over the current editor. Removing an entry deliberately
# leaves its project folder, database, and grants available for re-adding later.
function Show-ProjectPicker {
    param([switch]$Validate)
    $picker = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Choose project" Width="650" Height="420" MinWidth="420" MinHeight="280"
        WindowStartupLocation="CenterOwner" ShowInTaskbar="False" FontFamily="Segoe UI" FontSize="14"
        Background="{DynamicResource Canvas}" Foreground="{DynamicResource Ink}">
  <DockPanel Margin="18">
    <TextBlock DockPanel.Dock="Top" Text="Saved projects" FontSize="20" FontWeight="SemiBold" Margin="0,0,0,10"/>
    <StackPanel DockPanel.Dock="Bottom" Margin="0,11,0,0">
      <TextBlock x:Name="PickerLegacy" TextWrapping="Wrap" Foreground="{DynamicResource Muted}" Margin="0,0,0,8"/>
      <TextBlock x:Name="PickerStatus" TextWrapping="Wrap" Margin="0,0,0,10"/>
      <DockPanel LastChildFill="False">
        <Button x:Name="RemoveSaved" DockPanel.Dock="Left" Content="Remove from list" IsEnabled="False"/>
        <Button x:Name="OpenSaved" DockPanel.Dock="Right" Content="Open project" IsDefault="True" IsEnabled="False"/>
        <Button DockPanel.Dock="Right" Content="Cancel" IsCancel="True" Margin="0,0,8,0"/>
      </DockPanel>
    </StackPanel>
    <ListBox x:Name="SavedProjects" AutomationProperties.Name="Saved projects"/>
  </DockPanel>
</Window>
'@)
    $picker.Resources.MergedDictionaries.Add($window.Resources)
    if (-not $Validate) {
        $picker.Owner = $window
    }
    $list = $picker.FindName('SavedProjects')
    $status = $picker.FindName('PickerStatus')
    $legacy = $picker.FindName('PickerLegacy')
    $open = $picker.FindName('OpenSaved')
    $remove = $picker.FindName('RemoveSaved')
    $list.Add_SelectionChanged({
        $selected = $null -ne $list.SelectedItem
        $open.IsEnabled = $selected
        $remove.IsEnabled = $selected
        if ($selected) {
            $status.Text = 'Selected ' + $list.SelectedItem.title + '. Double-click it or choose Open project.'
        }
    })
    $open.Add_Click({
        $selected = $list.SelectedItem
        if ($null -eq $selected -or -not (Confirm-Discard $picker)) {
            return
        }
        try {
            Open-Project $selected.subtitle -RequireSaved
            $picker.Close()
        } catch {
            $status.Text = $_.Exception.Message
        }
    })
    $list.Add_MouseDoubleClick({
        param($sender, $event)
        if ($event.ChangedButton -eq 'Left' -and
            [Windows.Controls.ItemsControl]::ContainerFromElement($list, $event.OriginalSource)) {
            $open.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
            $event.Handled = $true
        }
    })
    $remove.Add_Click({
        $selected = $list.SelectedItem
        if ($null -eq $selected) {
            return
        }
        $isCurrent = $state.Root -eq $selected.subtitle
        if ($isCurrent -and -not (Confirm-Discard $picker)) {
            return
        }
        $message = 'Remove "' + $selected.title + '" from this list? Its folder and SendMemBox memory will be kept.'
        if ([Windows.MessageBox]::Show($picker, $message, 'Remove project from list', 'YesNo', 'Question', 'No') -ne 'Yes') {
            return
        }
        try {
            [void](Invoke-Memory $env:SENDMEMBOX_HOME 'remove-project' @{id = $selected.id})
            if ($isCurrent) {
                Open-Project
            }
            Update-ProjectPicker $list $status $legacy
        } catch {
            $status.Text = $_.Exception.Message
        }
    })
    Update-ProjectPicker $list $status $legacy
    if ($Validate) {
        $picker.Measure([Windows.Size]::new(650, 420))
        $picker.Arrange([Windows.Rect]::new(0, 0, 650, 420))
        if ($state.Enrolled -and (-not ($list.Items | Where-Object { $_.subtitle -eq $state.Root }) -or
            -not $open.IsEnabled -or -not $remove.IsEnabled -or $list.SelectedItem.subtitle -ne $state.Root)) {
            throw 'The saved project chooser did not load its selection or actions.'
        }
        $picker.Close()
        return
    }
    [void]$picker.ShowDialog()
}

# Search history within the selected project and apply the two visible filters.
function Refresh-History {
    param([string]$Query = $state.HistorySearch, [switch]$Append)
    if (-not $state.Root) {
        return
    }
    $body = @{}
    if ($controls.SourceFilter.SelectedIndex -gt 0) {
        $body.source = @('', 'codex', 'claude')[$controls.SourceFilter.SelectedIndex]
    }
    if ($controls.SpeakerFilter.SelectedIndex -gt 0) {
        $body.speaker = @('', 'user', 'assistant')[$controls.SpeakerFilter.SelectedIndex]
    }
    $next = $null
    if ($Query) {
        $body.query = $Query
        $results = @(Invoke-Memory $state.Root 'search-history' $body)
    } else {
        if ($Append) {
            $body.after = $state.HistoryNext
        }
        $page = Invoke-Memory $state.Root 'browse-history' $body
        $results = $page.items
        $next = $page.next
    }
    if (-not $Append) {
        $controls.HistoryList.ItemsSource = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
        $controls.HistoryHeading.Text = 'Imported dialogue'
        $controls.HistoryText.Text = 'Select a turn to read the dialogue.'
    }
    foreach ($result in $results) {
        $timeLabel = ''
        if ($result.timestamp) {
            $timeLabel = ([datetime]$result.timestamp).ToLocalTime().ToString('yyyy-MM-dd HH:mm')
        }
        $controls.HistoryList.ItemsSource.Add([pscustomobject]@{
            session = $result.session
            ordinal = $result.ordinal
            title = $result.excerpt
            subtitle = $result.source + ' | ' + $result.role
            timeLabel = $timeLabel
        })
    }
    $state.HistorySearch = $Query
    $state.HistoryNext = $next
    $controls.MoreHistory.Visibility = 'Collapsed'
    if ($null -ne $next) {
        $controls.MoreHistory.Visibility = 'Visible'
    }
    $controls.HistoryListHeading.Text = 'Imported turns'
    if ($Query) {
        $controls.HistoryListHeading.Text = 'Matching turns'
    }
    $count = $controls.HistoryList.Items.Count
    if ($count -eq 0) {
        $controls.HistoryText.Text = 'No imported turns match the current view.'
    }
    Set-Status ($count.ToString() + ' conversation turns shown.')
}

# Wire explicit button and keyboard actions. Errors appear in the status bar and
# leave the current editor intact for correction or retry.
$controls.SwitchTheme.Add_Click({
    if ($state.Theme -eq 'Dark') {
        Set-DesktopTheme 'Light'
    } else {
        Set-DesktopTheme 'Dark'
    }
    if (-not $Check) {
        try {
            Save-DesktopTheme
        } catch {
            Set-Status 'Theme changed for this window. The preference could not be saved.'
        }
    }
})
$controls.AddProject.Add_Click({
    if (-not (Confirm-Discard)) {
        return
    }
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    try {
        $dialog.Description = 'Select the folder to add to SendMemBox'
        $dialog.ShowNewFolderButton = $false
        if ($state.Root) {
            $dialog.SelectedPath = $state.Root
        } else {
            $dialog.SelectedPath = [Environment]::GetFolderPath('MyDocuments')
        }
        if ($dialog.ShowDialog() -eq 'OK') {
            Open-Project $dialog.SelectedPath 'enroll'
        }
    } catch {
        Set-Status $_.Exception.Message
    } finally {
        $dialog.Dispose()
    }
})
$controls.ChooseProject.Add_Click({
    try {
        Show-ProjectPicker
    } catch {
        Set-Status $_.Exception.Message
    }
})
$controls.NewNote.Add_Click({
    if (Confirm-Discard) {
        Set-Editor $null
        $controls.NoteList.SelectedIndex = -1
        $state.SelectedItem = $null
        [void]$controls.DecisionText.Focus()
    }
})
$controls.SearchNotes.Add_Click({
    try {
        Refresh-Notes
    } catch {
        Set-Status $_.Exception.Message
    }
})
$controls.ReloadNotes.Add_Click({
    try {
        Refresh-Notes
        if ($state.Revision -gt 0 -and (Get-EditorNote | ConvertTo-Json -Compress) -ceq $state.Baseline) {
            $note = Invoke-Memory $state.Root 'note' @{id = $state.NoteId}
            Set-Editor $note
        }
    } catch {
        Set-Status $_.Exception.Message
    }
})
$controls.NoteQuery.Add_KeyDown({
    param($sender, $event)
    if ($event.Key -eq 'Enter') {
        $event.Handled = $true
        $controls.SearchNotes.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    }
})
$controls.NoteList.Add_SelectionChanged({
    if ($state.SuppressSelection -or $null -eq $controls.NoteList.SelectedItem) {
        return
    }
    try {
        if (Confirm-Discard) {
            $item = $controls.NoteList.SelectedItem
            $note = Invoke-Memory $state.Root 'note' @{id = $item.id}
            if ($null -eq $note) {
                Set-Status 'This decision was removed. Search again to refresh the list.'
            } else {
                Set-Editor $note
                $state.SelectedItem = $item
                return
            }
        }
    } catch {
        Set-Status $_.Exception.Message
    }
    $state.SuppressSelection = $true
    $controls.NoteList.SelectedItem = $state.SelectedItem
    $state.SuppressSelection = $false
})
$controls.SaveNote.Add_Click({
    if ([Windows.MessageBox]::Show($window, 'Save the decision exactly as shown in the editor?',
        'Save decision', 'YesNo', 'Question', 'No') -ne 'Yes') {
        return
    }
    try {
        $note = Invoke-Memory $state.Root 'save' @{id = $state.NoteId; rev = $state.Revision; note = (Get-EditorNote)}
        Set-Editor $note
        Refresh-Notes
        Set-Status ('Saved revision ' + $note.rev + '.')
    } catch {
        Set-Status $_.Exception.Message
    }
})
$controls.SearchHistory.Add_Click({
    try {
        Refresh-History -Query $controls.HistoryQuery.Text.Trim()
    } catch {
        Set-Status $_.Exception.Message
    }
})
$controls.ReloadHistory.Add_Click({
    $importError = $null
    try {
        $preview = Invoke-Memory $state.Root 'preview-codex-imports'
        if ($preview.candidates.Count -gt 0) {
            $files = foreach ($candidate in $preview.candidates) {
                $candidate.name + ' (' + $candidate.turns + ' turns)'
            }
            $message = "Import these Codex logs into the open project?`n`n" +
                ($files -join "`n") + "`n`nRetrieved excerpts may reach the client provider."
            if ([Windows.MessageBox]::Show($window, $message, 'Import Codex conversations',
                'YesNo', 'Question', 'No') -eq 'Yes') {
                [void](Invoke-Memory $state.Root 'import-codex-previews' @{candidates = @($preview.candidates)})
            }
        }
    } catch {
        $importError = $_.Exception.Message
    }
    try {
        Refresh-History
        if ($importError) {
            Set-Status $importError
        }
    } catch {
        Set-Status $_.Exception.Message
    }
})
$refreshHistoryFilters = {
    try {
        Refresh-History
    } catch {
        $controls.MoreHistory.Visibility = 'Collapsed'
        Set-Status $_.Exception.Message
    }
}
$controls.SourceFilter.Add_SelectionChanged($refreshHistoryFilters)
$controls.SpeakerFilter.Add_SelectionChanged($refreshHistoryFilters)
$controls.MoreHistory.Add_Click({
    if ($null -ne $state.HistoryNext) {
        try {
            Refresh-History -Append
        } catch {
            Set-Status $_.Exception.Message
        }
    }
})
$controls.HistoryQuery.Add_KeyDown({
    param($sender, $event)
    if ($event.Key -eq 'Enter') {
        $event.Handled = $true
        $controls.SearchHistory.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    }
})
$controls.HistoryList.Add_SelectionChanged({
    $item = $controls.HistoryList.SelectedItem
    if ($null -eq $item) {
        return
    }
    try {
        $turns = @(Invoke-Memory $state.Root 'read-history' @{session = $item.session; from = [int]$item.ordinal})
        $controls.HistoryHeading.Text = 'Imported dialogue | untrusted history'
        if ($turns.Count -gt 0) {
            $controls.HistoryText.Text = ($turns | ForEach-Object {
                $_.role + ' | Turn ' + $_.ordinal + [Environment]::NewLine + $_.text
            }) -join ([Environment]::NewLine * 2)
        } else {
            $controls.HistoryText.Text = 'This conversation is no longer available. Refresh its import from the CLI.'
        }
    } catch {
        Set-Status $_.Exception.Message
    }
})
$window.Add_Closing({
    param($sender, $event)
    $event.Cancel = -not (Confirm-Discard)
})

# Layout smoke checks can run without leaving an interactive window open.
if ($Check) {
    Open-Project ([Environment]::CurrentDirectory)
    Show-ProjectPicker -Validate
    if ($state.Enrolled -and ($controls.ProjectName.Visibility -ne 'Visible' -or
        $controls.ProjectPath.Text -ne $state.Root -or $controls.StatusText.Text -notlike 'Opened *')) {
        throw 'The active project was not visibly identified.'
    }
    if ($controls.NoteList.Items.Count -gt 0) {
        $controls.NoteList.SelectedIndex = 0
        if ($state.Revision -lt 1 -or -not $controls.DecisionText.Text) {
            throw 'The selected decision did not load into the editor.'
        }
        $savedText = $controls.DecisionText.Text
        $controls.DecisionText.Text = 'Unsaved refresh check'
        $controls.ReloadNotes.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        if ($controls.DecisionText.Text -ne 'Unsaved refresh check' -or $controls.StatusText.Text -notlike '* decisions shown.') {
            throw 'Refreshing decisions did not preserve the unsaved edit.'
        }
        $controls.DecisionText.Text = $savedText
        Write-Output 'Decision refresh verified.'
    }
    if ($controls.HistoryList.Items.Count -gt 0) {
        $controls.HistoryList.SelectedIndex = 0
        if ($controls.HistoryHeading.Text -ne 'Imported dialogue | untrusted history') {
            throw 'The selected conversation turn did not load.'
        }
        $controls.SpeakerFilter.SelectedIndex = 1
        foreach ($item in $controls.HistoryList.Items) {
            if ($item.subtitle -notlike '* | user') {
                throw 'The speaker dropdown did not filter imported turns.'
            }
        }
        $controls.HistoryQuery.Text = [Guid]::NewGuid().ToString('N')
        $controls.SearchHistory.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        $controls.SourceFilter.SelectedIndex = 1
        if ($controls.HistoryListHeading.Text -ne 'Matching turns' -or $controls.HistoryList.Items.Count -ne 0) {
            throw 'Conversation search did not stay active when changing a filter.'
        }
        $controls.HistoryQuery.Clear()
        $controls.ReloadHistory.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        if ($controls.HistoryListHeading.Text -ne 'Matching turns' -or $controls.HistoryList.Items.Count -ne 0 -or
            $controls.SourceFilter.SelectedIndex -ne 1 -or $controls.SpeakerFilter.SelectedIndex -ne 1 -or
            $controls.StatusText.Text -ne '0 conversation turns shown.') {
            throw 'Refreshing conversations did not preserve the applied search and filters.'
        }
        Write-Output 'Conversation refresh verified.'
        $controls.SourceFilter.SelectedIndex = 0
        $controls.SpeakerFilter.SelectedIndex = 0
        $controls.HistoryQuery.Clear()
        $controls.SearchHistory.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        if ($controls.HistoryListHeading.Text -ne 'Imported turns' -or $controls.HistoryList.Items.Count -eq 0) {
            throw 'Blank conversation search did not restore the imported turns.'
        }
        Write-Output 'Conversation browsing, filtering, and search verified.'
    }
    # Measure the client content directly. Reserve 32 units for Windows chrome
    # and check both the minimum supported layout and the startup layout.
    $sizes = @(
        [Windows.Size]::new($window.MinWidth, $window.MinHeight - 32)
        [Windows.Size]::new($window.Width, $window.Height - 32)
    )
    foreach ($size in $sizes) {
        $window.Content.Measure($size)
        $window.Content.Arrange([Windows.Rect]::new($size))
        $window.Content.UpdateLayout()
        $author = $controls.AuthorText
        $authorBounds = $author.TransformToAncestor($controls.EditorScroll).TransformBounds(
            [Windows.Rect]::new(0, 0, $author.ActualWidth, $author.ActualHeight))
        if ($controls.EditorScroll.ViewportHeight -le 0 -or $controls.EditorScroll.ScrollableHeight -gt 0.5 -or
            $author.ActualHeight -le 0 -or $authorBounds.Bottom -gt ($controls.EditorScroll.ViewportHeight + 1) -or
            $controls.NewNote.ActualHeight -gt 32 -or $controls.SaveNote.ActualHeight -gt 32) {
            throw 'The editor fields or buttons do not fit the tested window layout.'
        }
    }
    $original = $state.Theme
    $draft = Get-EditorNote | ConvertTo-Json -Compress
    $before = $window.Background.Color
    $click = [Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)
    $controls.SwitchTheme.RaiseEvent($click)
    if ($state.Theme -eq $original -or $window.Background.Color -eq $before -or
        (Get-EditorNote | ConvertTo-Json -Compress) -cne $draft) {
        throw 'Switching themes did not update the window while preserving the editor.'
    }
    $controls.SwitchTheme.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if ($state.Theme -ne $original -or $window.Background.Color -ne $before) {
        throw 'Switching themes did not restore the initial palette.'
    }
    # Exercise creation and atomic replacement without writing the user's preference.
    $themeFile = Join-Path $env:SENDMEMBOX_HOME ('theme-check-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        foreach ($name in 'Dark', 'Light') {
            Set-DesktopTheme $name
            $expectedHeader = [Windows.Media.ColorConverter]::ConvertFromString($palettes[$name].Header)
            $sunVisible = $controls.SunIcon.Visibility -eq 'Visible'
            $moonVisible = $controls.MoonIcon.Visibility -eq 'Visible'
            if ($controls.HeaderBar.Background.Color -ne $expectedHeader -or
                $sunVisible -ne ($name -eq 'Dark') -or $moonVisible -ne ($name -eq 'Light')) {
                throw 'The header or theme icon does not match the active palette.'
            }
            Save-DesktopTheme
            if ((Read-DesktopTheme) -cne $name) {
                throw 'The saved theme preference could not be loaded.'
            }
        }
    } finally {
        [IO.File]::Delete($themeFile)
    }
    Write-Output ('Color themes verified. Initial theme: ' + $original + '.')
    Write-Output 'Saved project chooser verified.'
    Write-Output 'Compact desktop layout verified.'
    Write-Output 'SendMemBox window, project selection, and editor verified.'
    return
}
Set-Editor $null
# Keep the window on screen if the available desktop is below the normal minimum.
$workHeight = [Windows.SystemParameters]::WorkArea.Height
if ($workHeight -gt 0) {
    $window.MinHeight = [Math]::Min($window.MinHeight, $workHeight)
    $window.Height = [Math]::Min($window.Height, $workHeight)
}
try {
    Open-Project ([Environment]::CurrentDirectory)
} catch {
    Set-Status 'Choose a saved project or use Add new to select a folder.'
}
[void]$window.ShowDialog()
