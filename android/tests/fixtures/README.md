# Reader fixtures

kairos-reader-test.pdf is a synthetic two-page 420 by 500 point document created for third-party reader compatibility checks. Page one has PAGE 1 and one black square; page two has PAGE 2 and two black squares. Both pages have a frame, English navigation hints and page numbering. There is no personal or third-party book content.

The fixture uses ReportLab's standard Helvetica fonts and invariant output mode. Validate both pages through a PDF renderer and on the guest before accepting page-turn behavior. A changed bitmap alone is insufficient: verify the expected page marker and the restored first page.

The page aspect ratio fits the Kindle viewer at page-width zoom, avoiding an extra mostly blank overflow viewport. The earlier A5 revision remains in Git history and was not used to accept a completed page cycle.
