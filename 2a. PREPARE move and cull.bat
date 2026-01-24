@taskkill /IM Dropbox.exe /F

@REM @python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\\open-next-pixinsight-instance.py"
@REM @python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\\open-next-pixinsight-instance.py"

@python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\prepare-raw.py"

@REM always reject based on RMS 100%
@echo "C8Ef10, RMS>2, auto=100%"
@python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\cull.py" --srcdir "F:\Astrophotography\Data\C8E@f10.0+ZWO ASI2600MM Pro\10_Blink" --rejectdir "C:\tmp" --max_hfr=7000 --max_rms=2 --auto_yes_percent=101

@echo "C8Ef10, HFR>7, auto=30%"
@python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\cull.py" --srcdir "F:\Astrophotography\Data\C8E@f10.0+ZWO ASI2600MM Pro\10_Blink" --rejectdir "C:\tmp" --max_hfr=7 --max_rms=2000 --auto_yes_percent=30

@REM always reject based on RMS 100%
@echo "SQA55, RMS>2 auto=100%"
@python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\cull.py" --srcdir "F:\Astrophotography\Data\SQA55@f5.3+ATR585M\10_Blink" --rejectdir "C:\tmp" --max_hfr=4000 --max_rms=2 --auto_yes_percent=101

@echo "SQA55, HFR>4 auto=10%"
@python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\cull.py" --srcdir "F:\Astrophotography\Data\SQA55@f5.3+ATR585M\10_Blink" --rejectdir "C:\tmp" --max_hfr=4 --max_rms=2000 --auto_yes_percent=10

@start /d "C:\Program Files (x86)\Dropbox\Client\" Dropbox.exe

@pause

@REM @echo "R135, HFR>4, RMS>2 auto=30%"
@REM @python "%DROPBOX%\Family Room\Astrophotography\Data\scripts\cull.py" --srcdir "F:\Astrophotography\Data\R135@f2.8+AP26CC\10_Blink" --rejectdir "C:\tmp" --max_hfr=4 --max_rms=2 --auto_yes_percent=30
