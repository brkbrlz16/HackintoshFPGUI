// FingerprintArt.swift - the fingerprint drawings (original artwork of this project) and the
// system's own fingerprint symbol.
// SPDX-License-Identifier: GPL-2.0-or-later
//
// macOS draws the "touchid" SF Symbol at run time (nothing of Apple's is copied into this
// repo). The ridge drawing for enrollment is this project's own: 8 ridges in 20 pieces that
// light up as the reader learns the finger.

import SwiftUI
import AppKit

enum Ridges {
    /// In a 220 x 248 box (enrollment drawing): 8 closed ridges around a small hook, cut into
    /// 20 pieces that light up one per accepted press, from the middle outwards.
    static let big: [[CGPoint]] = [
        [CGPoint(x: 100.6, y: 119.8), CGPoint(x: 103.7, y: 114.3), CGPoint(x: 108.7, y: 111.7), CGPoint(x: 114.0, y: 112.7), CGPoint(x: 118.2, y: 116.9), CGPoint(x: 120.0, y: 123.2), CGPoint(x: 118.9, y: 129.7), CGPoint(x: 115.2, y: 134.6), CGPoint(x: 110.0, y: 136.4)],
        [CGPoint(x: 93.5, y: 142.4), CGPoint(x: 90.1, y: 136.1), CGPoint(x: 88.2, y: 129.0), CGPoint(x: 87.9, y: 121.4), CGPoint(x: 89.3, y: 114.0), CGPoint(x: 92.3, y: 107.4), CGPoint(x: 96.6, y: 102.0), CGPoint(x: 101.9, y: 98.3), CGPoint(x: 107.9, y: 96.6), CGPoint(x: 114.0, y: 96.9), CGPoint(x: 119.8, y: 99.3), CGPoint(x: 124.9, y: 103.5), CGPoint(x: 128.8, y: 109.3), CGPoint(x: 131.3, y: 116.2), CGPoint(x: 132.2, y: 123.7), CGPoint(x: 131.4, y: 131.3), CGPoint(x: 129.0, y: 138.2), CGPoint(x: 125.2, y: 144.1), CGPoint(x: 120.2, y: 148.5), CGPoint(x: 114.4, y: 151.0), CGPoint(x: 108.3, y: 151.4), CGPoint(x: 102.3, y: 149.8), CGPoint(x: 97.0, y: 146.3)],
        [CGPoint(x: 75.7, y: 127.7), CGPoint(x: 75.8, y: 119.9), CGPoint(x: 76.9, y: 112.2), CGPoint(x: 79.2, y: 105.0), CGPoint(x: 82.5, y: 98.3), CGPoint(x: 86.8, y: 92.6), CGPoint(x: 91.8, y: 87.8), CGPoint(x: 97.4, y: 84.3), CGPoint(x: 103.4, y: 82.1), CGPoint(x: 109.7, y: 81.3), CGPoint(x: 116.0, y: 82.0), CGPoint(x: 122.0, y: 84.0), CGPoint(x: 127.7, y: 87.4), CGPoint(x: 132.8, y: 92.1), CGPoint(x: 137.1, y: 97.7), CGPoint(x: 140.5, y: 104.3), CGPoint(x: 142.9, y: 111.5)],
        [CGPoint(x: 144.3, y: 120.3), CGPoint(x: 144.2, y: 128.1), CGPoint(x: 143.1, y: 135.8), CGPoint(x: 140.8, y: 143.0), CGPoint(x: 137.5, y: 149.7), CGPoint(x: 133.2, y: 155.4), CGPoint(x: 128.2, y: 160.2), CGPoint(x: 122.6, y: 163.7), CGPoint(x: 116.6, y: 165.9), CGPoint(x: 110.3, y: 166.7), CGPoint(x: 104.0, y: 166.0), CGPoint(x: 98.0, y: 164.0), CGPoint(x: 92.3, y: 160.6), CGPoint(x: 87.2, y: 155.9), CGPoint(x: 82.9, y: 150.3), CGPoint(x: 79.5, y: 143.7), CGPoint(x: 77.1, y: 136.5)],
        [CGPoint(x: 70.5, y: 93.4), CGPoint(x: 74.1, y: 87.1), CGPoint(x: 78.4, y: 81.6), CGPoint(x: 83.2, y: 76.7), CGPoint(x: 88.5, y: 72.7), CGPoint(x: 94.2, y: 69.6), CGPoint(x: 100.2, y: 67.5), CGPoint(x: 106.3, y: 66.4), CGPoint(x: 112.5, y: 66.3), CGPoint(x: 118.7, y: 67.2), CGPoint(x: 124.7, y: 69.2), CGPoint(x: 130.4, y: 72.1), CGPoint(x: 135.8, y: 75.9), CGPoint(x: 140.7, y: 80.6), CGPoint(x: 145.1, y: 86.0), CGPoint(x: 148.9, y: 92.1), CGPoint(x: 151.9, y: 98.8), CGPoint(x: 154.3, y: 106.0), CGPoint(x: 155.8, y: 113.4), CGPoint(x: 156.5, y: 121.1), CGPoint(x: 156.4, y: 128.8), CGPoint(x: 155.5, y: 136.4), CGPoint(x: 153.8, y: 143.8)],
        [CGPoint(x: 149.5, y: 154.6), CGPoint(x: 145.9, y: 160.9), CGPoint(x: 141.6, y: 166.4), CGPoint(x: 136.8, y: 171.3), CGPoint(x: 131.5, y: 175.3), CGPoint(x: 125.8, y: 178.4), CGPoint(x: 119.8, y: 180.5), CGPoint(x: 113.7, y: 181.6), CGPoint(x: 107.5, y: 181.7), CGPoint(x: 101.3, y: 180.8), CGPoint(x: 95.3, y: 178.8), CGPoint(x: 89.6, y: 175.9), CGPoint(x: 84.2, y: 172.1), CGPoint(x: 79.3, y: 167.4), CGPoint(x: 74.9, y: 162.0), CGPoint(x: 71.1, y: 155.9), CGPoint(x: 68.1, y: 149.2), CGPoint(x: 65.7, y: 142.0), CGPoint(x: 64.2, y: 134.6), CGPoint(x: 63.5, y: 126.9), CGPoint(x: 63.6, y: 119.2), CGPoint(x: 64.5, y: 111.6), CGPoint(x: 66.2, y: 104.2)],
        [CGPoint(x: 88.9, y: 55.9), CGPoint(x: 94.8, y: 53.6), CGPoint(x: 100.8, y: 52.0), CGPoint(x: 106.9, y: 51.2), CGPoint(x: 113.1, y: 51.2), CGPoint(x: 119.2, y: 52.0), CGPoint(x: 125.2, y: 53.6), CGPoint(x: 131.1, y: 55.9), CGPoint(x: 136.7, y: 59.0), CGPoint(x: 142.0, y: 62.9), CGPoint(x: 147.0, y: 67.3), CGPoint(x: 151.6, y: 72.4), CGPoint(x: 155.7, y: 78.1), CGPoint(x: 159.3, y: 84.3), CGPoint(x: 162.4, y: 90.9), CGPoint(x: 164.9, y: 97.9), CGPoint(x: 166.8, y: 105.1), CGPoint(x: 168.1, y: 112.6), CGPoint(x: 168.7, y: 120.2)],
        [CGPoint(x: 168.1, y: 135.4), CGPoint(x: 166.8, y: 142.9), CGPoint(x: 164.9, y: 150.1), CGPoint(x: 162.4, y: 157.1), CGPoint(x: 159.3, y: 163.7), CGPoint(x: 155.7, y: 169.9), CGPoint(x: 151.6, y: 175.6), CGPoint(x: 147.0, y: 180.7), CGPoint(x: 142.0, y: 185.1), CGPoint(x: 136.7, y: 189.0), CGPoint(x: 131.1, y: 192.1), CGPoint(x: 125.2, y: 194.4), CGPoint(x: 119.2, y: 196.0), CGPoint(x: 113.1, y: 196.8), CGPoint(x: 106.9, y: 196.8), CGPoint(x: 100.8, y: 196.0), CGPoint(x: 94.8, y: 194.4), CGPoint(x: 88.9, y: 192.1), CGPoint(x: 83.3, y: 189.0)],
        [CGPoint(x: 73.0, y: 180.7), CGPoint(x: 68.4, y: 175.6), CGPoint(x: 64.3, y: 169.9), CGPoint(x: 60.7, y: 163.7), CGPoint(x: 57.6, y: 157.1), CGPoint(x: 55.1, y: 150.1), CGPoint(x: 53.2, y: 142.9), CGPoint(x: 51.9, y: 135.4), CGPoint(x: 51.3, y: 127.8), CGPoint(x: 51.3, y: 120.2), CGPoint(x: 51.9, y: 112.6), CGPoint(x: 53.2, y: 105.1), CGPoint(x: 55.1, y: 97.9), CGPoint(x: 57.6, y: 90.9), CGPoint(x: 60.7, y: 84.3), CGPoint(x: 64.3, y: 78.1), CGPoint(x: 68.4, y: 72.4), CGPoint(x: 73.0, y: 67.3), CGPoint(x: 78.0, y: 62.9)],
        [CGPoint(x: 129.6, y: 39.4), CGPoint(x: 135.3, y: 41.8), CGPoint(x: 140.9, y: 44.7), CGPoint(x: 146.3, y: 48.3), CGPoint(x: 151.4, y: 52.4), CGPoint(x: 156.2, y: 57.1), CGPoint(x: 160.6, y: 62.2), CGPoint(x: 164.7, y: 67.8), CGPoint(x: 168.4, y: 73.8), CGPoint(x: 171.6, y: 80.2), CGPoint(x: 174.4, y: 86.9), CGPoint(x: 176.7, y: 93.9), CGPoint(x: 178.6, y: 101.1), CGPoint(x: 179.9, y: 108.4), CGPoint(x: 180.7, y: 115.9), CGPoint(x: 181.0, y: 123.4), CGPoint(x: 180.8, y: 131.0), CGPoint(x: 180.0, y: 138.5), CGPoint(x: 178.8, y: 145.8), CGPoint(x: 177.0, y: 153.1), CGPoint(x: 174.8, y: 160.1), CGPoint(x: 172.0, y: 166.8), CGPoint(x: 168.9, y: 173.2)],
        [CGPoint(x: 159.3, y: 187.3), CGPoint(x: 154.8, y: 192.3), CGPoint(x: 149.9, y: 196.8), CGPoint(x: 144.7, y: 200.8), CGPoint(x: 139.3, y: 204.2), CGPoint(x: 133.6, y: 207.0), CGPoint(x: 127.8, y: 209.2), CGPoint(x: 121.9, y: 210.8), CGPoint(x: 115.9, y: 211.7), CGPoint(x: 109.8, y: 212.0), CGPoint(x: 103.7, y: 211.7), CGPoint(x: 97.7, y: 210.7), CGPoint(x: 91.7, y: 209.1), CGPoint(x: 85.9, y: 206.8), CGPoint(x: 80.3, y: 204.0), CGPoint(x: 74.9, y: 200.5), CGPoint(x: 69.7, y: 196.5), CGPoint(x: 64.9, y: 192.0), CGPoint(x: 60.4, y: 186.9), CGPoint(x: 56.2, y: 181.4), CGPoint(x: 52.4, y: 175.5), CGPoint(x: 49.1, y: 169.2), CGPoint(x: 46.2, y: 162.6)],
        [CGPoint(x: 41.1, y: 145.3), CGPoint(x: 39.9, y: 137.9), CGPoint(x: 39.2, y: 130.4), CGPoint(x: 39.0, y: 122.9), CGPoint(x: 39.3, y: 115.4), CGPoint(x: 40.2, y: 107.9), CGPoint(x: 41.6, y: 100.5), CGPoint(x: 43.4, y: 93.4), CGPoint(x: 45.8, y: 86.4), CGPoint(x: 48.6, y: 79.7), CGPoint(x: 51.9, y: 73.4), CGPoint(x: 55.6, y: 67.4), CGPoint(x: 59.7, y: 61.8), CGPoint(x: 64.2, y: 56.7), CGPoint(x: 69.0, y: 52.1), CGPoint(x: 74.1, y: 48.0), CGPoint(x: 79.5, y: 44.5), CGPoint(x: 85.1, y: 41.6), CGPoint(x: 90.9, y: 39.2), CGPoint(x: 96.8, y: 37.5), CGPoint(x: 102.8, y: 36.4), CGPoint(x: 108.9, y: 36.0), CGPoint(x: 115.0, y: 36.2)],
        [CGPoint(x: 176.4, y: 61.9), CGPoint(x: 180.0, y: 68.3), CGPoint(x: 183.2, y: 75.0), CGPoint(x: 186.0, y: 82.0), CGPoint(x: 188.3, y: 89.3), CGPoint(x: 190.2, y: 96.7), CGPoint(x: 191.7, y: 104.3), CGPoint(x: 192.6, y: 112.0), CGPoint(x: 193.1, y: 119.8), CGPoint(x: 193.1, y: 127.6), CGPoint(x: 192.7, y: 135.4), CGPoint(x: 191.8, y: 143.1), CGPoint(x: 190.4, y: 150.7), CGPoint(x: 188.5, y: 158.2), CGPoint(x: 186.2, y: 165.4), CGPoint(x: 183.5, y: 172.4), CGPoint(x: 180.3, y: 179.2), CGPoint(x: 176.7, y: 185.6), CGPoint(x: 172.8, y: 191.7)],
        [CGPoint(x: 160.1, y: 206.4), CGPoint(x: 154.9, y: 210.8), CGPoint(x: 149.5, y: 214.8), CGPoint(x: 143.8, y: 218.2), CGPoint(x: 138.0, y: 221.1), CGPoint(x: 132.0, y: 223.5), CGPoint(x: 125.9, y: 225.3), CGPoint(x: 119.7, y: 226.5), CGPoint(x: 113.4, y: 227.1), CGPoint(x: 107.1, y: 227.1), CGPoint(x: 100.8, y: 226.5), CGPoint(x: 94.6, y: 225.4), CGPoint(x: 88.5, y: 223.7), CGPoint(x: 82.5, y: 221.4), CGPoint(x: 76.6, y: 218.5), CGPoint(x: 70.9, y: 215.1), CGPoint(x: 65.5, y: 211.2), CGPoint(x: 60.3, y: 206.8), CGPoint(x: 55.4, y: 201.9)],
        [CGPoint(x: 43.6, y: 186.1), CGPoint(x: 40.0, y: 179.7), CGPoint(x: 36.8, y: 173.0), CGPoint(x: 34.0, y: 166.0), CGPoint(x: 31.7, y: 158.7), CGPoint(x: 29.8, y: 151.3), CGPoint(x: 28.3, y: 143.7), CGPoint(x: 27.4, y: 136.0), CGPoint(x: 26.9, y: 128.2), CGPoint(x: 26.9, y: 120.4), CGPoint(x: 27.3, y: 112.6), CGPoint(x: 28.2, y: 104.9), CGPoint(x: 29.6, y: 97.3), CGPoint(x: 31.5, y: 89.8), CGPoint(x: 33.8, y: 82.6), CGPoint(x: 36.5, y: 75.6), CGPoint(x: 39.7, y: 68.8), CGPoint(x: 43.3, y: 62.4), CGPoint(x: 47.2, y: 56.3)],
        [CGPoint(x: 59.9, y: 41.6), CGPoint(x: 65.1, y: 37.2), CGPoint(x: 70.5, y: 33.2), CGPoint(x: 76.2, y: 29.8), CGPoint(x: 82.0, y: 26.9), CGPoint(x: 88.0, y: 24.5), CGPoint(x: 94.1, y: 22.7), CGPoint(x: 100.3, y: 21.5), CGPoint(x: 106.6, y: 20.9), CGPoint(x: 112.9, y: 20.9), CGPoint(x: 119.2, y: 21.5), CGPoint(x: 125.4, y: 22.6), CGPoint(x: 131.5, y: 24.3), CGPoint(x: 137.5, y: 26.6), CGPoint(x: 143.4, y: 29.5), CGPoint(x: 149.1, y: 32.9), CGPoint(x: 154.5, y: 36.8), CGPoint(x: 159.7, y: 41.2), CGPoint(x: 164.6, y: 46.1)],
        [CGPoint(x: 205.4, y: 124.0), CGPoint(x: 205.2, y: 131.7), CGPoint(x: 204.6, y: 139.3), CGPoint(x: 203.6, y: 146.9), CGPoint(x: 202.2, y: 154.3), CGPoint(x: 200.4, y: 161.7), CGPoint(x: 198.3, y: 168.9), CGPoint(x: 195.7, y: 175.9), CGPoint(x: 192.9, y: 182.6), CGPoint(x: 189.6, y: 189.2), CGPoint(x: 186.0, y: 195.4), CGPoint(x: 182.2, y: 201.4), CGPoint(x: 178.0, y: 207.0), CGPoint(x: 173.5, y: 212.3), CGPoint(x: 168.7, y: 217.2), CGPoint(x: 163.7, y: 221.7), CGPoint(x: 158.5, y: 225.9), CGPoint(x: 153.1, y: 229.5), CGPoint(x: 147.5, y: 232.8), CGPoint(x: 141.7, y: 235.6), CGPoint(x: 135.8, y: 237.9), CGPoint(x: 129.8, y: 239.7)],
        [CGPoint(x: 110.0, y: 242.3), CGPoint(x: 103.8, y: 242.0), CGPoint(x: 97.7, y: 241.3), CGPoint(x: 91.6, y: 240.1), CGPoint(x: 85.5, y: 238.3), CGPoint(x: 79.6, y: 236.1), CGPoint(x: 73.8, y: 233.5), CGPoint(x: 68.2, y: 230.3), CGPoint(x: 62.7, y: 226.7), CGPoint(x: 57.4, y: 222.7), CGPoint(x: 52.4, y: 218.3), CGPoint(x: 47.6, y: 213.5), CGPoint(x: 43.0, y: 208.3), CGPoint(x: 38.8, y: 202.7), CGPoint(x: 34.8, y: 196.8), CGPoint(x: 31.2, y: 190.6), CGPoint(x: 27.9, y: 184.2), CGPoint(x: 24.9, y: 177.4), CGPoint(x: 22.3, y: 170.5), CGPoint(x: 20.0, y: 163.3), CGPoint(x: 18.2, y: 156.0), CGPoint(x: 16.7, y: 148.6)],
        [CGPoint(x: 14.6, y: 124.0), CGPoint(x: 14.8, y: 116.3), CGPoint(x: 15.4, y: 108.7), CGPoint(x: 16.4, y: 101.1), CGPoint(x: 17.8, y: 93.7), CGPoint(x: 19.6, y: 86.3), CGPoint(x: 21.7, y: 79.1), CGPoint(x: 24.3, y: 72.1), CGPoint(x: 27.1, y: 65.4), CGPoint(x: 30.4, y: 58.8), CGPoint(x: 34.0, y: 52.6), CGPoint(x: 37.8, y: 46.6), CGPoint(x: 42.0, y: 41.0), CGPoint(x: 46.5, y: 35.7), CGPoint(x: 51.3, y: 30.8), CGPoint(x: 56.3, y: 26.3), CGPoint(x: 61.5, y: 22.1), CGPoint(x: 66.9, y: 18.5), CGPoint(x: 72.5, y: 15.2), CGPoint(x: 78.3, y: 12.4), CGPoint(x: 84.2, y: 10.1), CGPoint(x: 90.2, y: 8.3)],
        [CGPoint(x: 110.0, y: 5.7), CGPoint(x: 116.2, y: 6.0), CGPoint(x: 122.3, y: 6.7), CGPoint(x: 128.4, y: 7.9), CGPoint(x: 134.5, y: 9.7), CGPoint(x: 140.4, y: 11.9), CGPoint(x: 146.2, y: 14.5), CGPoint(x: 151.8, y: 17.7), CGPoint(x: 157.3, y: 21.3), CGPoint(x: 162.6, y: 25.3), CGPoint(x: 167.6, y: 29.7), CGPoint(x: 172.4, y: 34.5), CGPoint(x: 177.0, y: 39.7), CGPoint(x: 181.2, y: 45.3), CGPoint(x: 185.2, y: 51.2), CGPoint(x: 188.8, y: 57.4), CGPoint(x: 192.1, y: 63.8), CGPoint(x: 195.1, y: 70.6), CGPoint(x: 197.7, y: 77.5), CGPoint(x: 200.0, y: 84.7), CGPoint(x: 201.8, y: 92.0), CGPoint(x: 203.3, y: 99.4)],
    ]
    /// In a 24 x 24 box (small glyph, used when the system symbol is missing).
    static let small: [[CGPoint]] = [
        [CGPoint(x: 11.6, y: 15.3), CGPoint(x: 11.2, y: 15.1), CGPoint(x: 10.7, y: 14.9), CGPoint(x: 10.4, y: 14.5), CGPoint(x: 10.1, y: 14.0), CGPoint(x: 9.9, y: 13.5), CGPoint(x: 9.8, y: 12.9), CGPoint(x: 9.8, y: 12.3), CGPoint(x: 9.9, y: 11.8), CGPoint(x: 10.0, y: 11.2), CGPoint(x: 10.3, y: 10.7), CGPoint(x: 10.6, y: 10.3), CGPoint(x: 11.0, y: 10.0), CGPoint(x: 11.5, y: 9.8), CGPoint(x: 11.9, y: 9.7), CGPoint(x: 12.4, y: 9.8), CGPoint(x: 12.8, y: 10.0), CGPoint(x: 13.2, y: 10.2), CGPoint(x: 13.6, y: 10.6), CGPoint(x: 13.9, y: 11.1), CGPoint(x: 14.1, y: 11.6), CGPoint(x: 14.2, y: 12.2), CGPoint(x: 14.2, y: 12.8), CGPoint(x: 14.1, y: 13.4), CGPoint(x: 13.9, y: 13.9)],
        [CGPoint(x: 9.6, y: 16.8), CGPoint(x: 9.0, y: 16.2), CGPoint(x: 8.5, y: 15.4), CGPoint(x: 8.1, y: 14.5), CGPoint(x: 7.9, y: 13.6), CGPoint(x: 7.8, y: 12.6), CGPoint(x: 7.8, y: 11.6), CGPoint(x: 8.1, y: 10.7), CGPoint(x: 8.4, y: 9.8), CGPoint(x: 8.9, y: 9.0), CGPoint(x: 9.5, y: 8.4), CGPoint(x: 10.1, y: 7.9), CGPoint(x: 10.9, y: 7.5), CGPoint(x: 11.7, y: 7.3), CGPoint(x: 12.5, y: 7.4), CGPoint(x: 13.2, y: 7.6), CGPoint(x: 14.0, y: 7.9), CGPoint(x: 14.6, y: 8.5), CGPoint(x: 15.2, y: 9.2), CGPoint(x: 15.6, y: 10.0), CGPoint(x: 16.0, y: 10.9), CGPoint(x: 16.1, y: 11.8), CGPoint(x: 16.2, y: 12.8), CGPoint(x: 16.1, y: 13.8), CGPoint(x: 15.8, y: 14.7)],
        [CGPoint(x: 6.6, y: 16.3), CGPoint(x: 6.1, y: 14.8), CGPoint(x: 5.8, y: 13.3), CGPoint(x: 5.8, y: 11.7), CGPoint(x: 6.1, y: 10.1), CGPoint(x: 6.6, y: 8.7), CGPoint(x: 7.4, y: 7.4), CGPoint(x: 8.4, y: 6.3), CGPoint(x: 9.5, y: 5.5), CGPoint(x: 10.8, y: 5.1), CGPoint(x: 12.1, y: 4.9), CGPoint(x: 13.4, y: 5.1), CGPoint(x: 14.6, y: 5.6), CGPoint(x: 15.7, y: 6.5), CGPoint(x: 16.7, y: 7.5), CGPoint(x: 17.4, y: 8.8), CGPoint(x: 17.9, y: 10.3), CGPoint(x: 18.2, y: 11.9), CGPoint(x: 18.1, y: 13.5), CGPoint(x: 17.8, y: 15.0), CGPoint(x: 17.3, y: 16.5), CGPoint(x: 16.5, y: 17.7), CGPoint(x: 15.5, y: 18.8), CGPoint(x: 14.3, y: 19.5), CGPoint(x: 13.1, y: 20.0)],
        [CGPoint(x: 3.8, y: 13.4), CGPoint(x: 3.8, y: 11.5), CGPoint(x: 4.1, y: 9.7), CGPoint(x: 4.7, y: 7.9), CGPoint(x: 5.5, y: 6.3), CGPoint(x: 6.6, y: 5.0), CGPoint(x: 7.9, y: 3.9), CGPoint(x: 9.3, y: 3.1), CGPoint(x: 10.8, y: 2.6), CGPoint(x: 12.3, y: 2.6), CGPoint(x: 13.9, y: 2.8), CGPoint(x: 15.3, y: 3.4), CGPoint(x: 16.7, y: 4.4), CGPoint(x: 17.9, y: 5.6), CGPoint(x: 18.8, y: 7.0), CGPoint(x: 19.5, y: 8.7), CGPoint(x: 20.0, y: 10.5), CGPoint(x: 20.2, y: 12.4), CGPoint(x: 20.0, y: 14.3), CGPoint(x: 19.6, y: 16.1), CGPoint(x: 19.0, y: 17.8), CGPoint(x: 18.0, y: 19.3), CGPoint(x: 16.9, y: 20.6), CGPoint(x: 15.5, y: 21.5), CGPoint(x: 14.1, y: 22.2)],
        [CGPoint(x: 2.4, y: 8.3), CGPoint(x: 3.3, y: 6.0), CGPoint(x: 4.7, y: 3.9), CGPoint(x: 6.3, y: 2.2), CGPoint(x: 8.2, y: 1.0), CGPoint(x: 10.3, y: 0.3), CGPoint(x: 12.4, y: 0.1), CGPoint(x: 14.6, y: 0.5), CGPoint(x: 16.6, y: 1.5), CGPoint(x: 18.4, y: 2.9), CGPoint(x: 19.9, y: 4.7), CGPoint(x: 21.1, y: 6.9), CGPoint(x: 21.8, y: 9.3), CGPoint(x: 22.2, y: 11.9), CGPoint(x: 22.1, y: 14.5), CGPoint(x: 21.5, y: 17.1), CGPoint(x: 20.5, y: 19.4), CGPoint(x: 19.1, y: 21.4), CGPoint(x: 17.4, y: 23.0), CGPoint(x: 15.5, y: 24.2), CGPoint(x: 13.4, y: 24.8), CGPoint(x: 11.3, y: 24.9), CGPoint(x: 9.2, y: 24.5), CGPoint(x: 7.2, y: 23.5), CGPoint(x: 5.4, y: 22.0)],
    ]
}

/// Strokes a set of arcs given in `box` coordinates, scaled to fit.
struct RidgeShape: Shape {
    let arcs: [[CGPoint]]
    let box: CGSize

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width / box.width, rect.height / box.height)
        let dx = rect.minX + (rect.width - box.width * s) / 2
        let dy = rect.minY + (rect.height - box.height * s) / 2
        var p = Path()
        for arc in arcs {
            guard let first = arc.first else { continue }
            p.move(to: CGPoint(x: dx + first.x * s, y: dy + first.y * s))
            for pt in arc.dropFirst() { p.addLine(to: CGPoint(x: dx + pt.x * s, y: dy + pt.y * s)) }
        }
        return p
    }
}

/// The enrollment drawing: `lit` of the 20 ridges in the accent colour, the rest grey.
struct EnrollRidges: View {
    var lit: Int
    var color: Color = Color(nsColor: .systemRed)

    var body: some View {
        let n = Ridges.big.count
        ZStack {
            ForEach(0..<n, id: \.self) { i in
                RidgeShape(arcs: [Ridges.big[i]], box: CGSize(width: 220, height: 248))
                    .stroke(i < lit ? color : Color.secondary.opacity(0.35),
                            style: StrokeStyle(lineWidth: 7.5 * 150 / 220, lineCap: .round))
                    .animation(.easeOut(duration: 0.25), value: lit)
            }
        }
        .frame(width: 150, height: 170)
        .accessibilityLabel("Fingerprint, \(lit) of \(n) areas captured")
    }
}

/// "Don't touch the reader now": the grey ridges with a red no-entry sign over them
/// (getting ready / calibrating).
struct NoTouchFingerprint: View {
    var body: some View {
        ZStack {
            EnrollRidges(lit: 0)
                .opacity(0.8)
            Image(systemName: "nosign")
                .font(.system(size: 120, weight: .light))
                .foregroundStyle(Color(nsColor: .systemRed))
        }
        .frame(width: 150, height: 170)
        .accessibilityLabel("Don't touch the fingerprint reader")
    }
}

/// The fingerprint symbol: macOS's own "touchid" SF Symbol, or our small glyph if absent.
struct FingerprintSymbol: View {
    var size: CGFloat
    var color: Color = Color(nsColor: .systemRed)

    var body: some View {
        if NSImage(systemSymbolName: "touchid", accessibilityDescription: nil) != nil {
            Image(systemName: "touchid")
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(color)
        } else {
            RidgeShape(arcs: Ridges.small, box: CGSize(width: 24, height: 24))
                .stroke(color, style: StrokeStyle(lineWidth: max(1.2, size / 16), lineCap: .round))
                .frame(width: size, height: size)
        }
    }
}
