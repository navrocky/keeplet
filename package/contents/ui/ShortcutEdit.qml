import QtQuick
import org.kde.kquickcontrols as KQC

// A key sequence field of the settings. Kept in a file of its own so that a missing org.kde.kquickcontrols
// only fails this component (the page hides the row) and not the whole page.
KQC.KeySequenceItem {
    id: item

    property string sequence: ""   // QKeySequence portable text, "" = none
    signal edited(string sequence)

    keySequence: sequence
    onKeySequenceModified: edited(keySequence.toString())
}
